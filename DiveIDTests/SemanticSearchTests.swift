import XCTest
@testable import DiveID
#if canImport(CoreML)
import CoreML
#endif

final class SemanticSearchTests: XCTestCase {
    func testSHA256Implementation() {
        XCTAssertEqual(SHA256Digest.hex(Data("abc".utf8)), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
    /// CC-005 made evidence matching the default. The semantic engine still needs its
    /// fingerprint-bound approval, so it must never be the default.
    func testProductionDefaultIsNeverTheUnapprovedSemanticEngine() {
        XCTAssertNotEqual(DescriptionRetrievalEngine.productionDefault, .experimentalCoreML)
        XCTAssertEqual(DescriptionRetrievalEngine.productionDefault, .evidence)
    }

    private struct TokenizerFixture: Decodable {
        struct FixtureCase: Decodable {
            let name: String
            let text: String
            let document: Bool
            let truncation: SemanticModelArtifactContract.Truncation
            let inputIDs: [Int32]
            let attentionMask: [Int32]
        }
        struct BasicCase: Decodable {
            let text: String
            let tokens: [String]
        }
        let vocabulary: [String: Int]
        let contract: SemanticModelArtifactContract
        let basicTokenCases: [BasicCase]
        let cases: [FixtureCase]
    }

    private func semanticContract(
        maximumSequenceLength: Int = 6,
        embeddingDimension: Int = 2,
        truncation: SemanticModelArtifactContract.Truncation = .end,
        pooling: SemanticModelArtifactContract.Pooling = .meanMasked
    ) -> SemanticModelArtifactContract {
        SemanticModelArtifactContract(contractVersion: 1, modelIdentifier: "synthetic.mechanics", modelVersion: "1",
            embeddingDimension: embeddingDimension, tokenizerIdentifier: "synthetic-vocab-1", preprocessingIdentifier: "synthetic-preprocess-1",
            tokenizerFingerprint: String(repeating: "a", count: 64), vocabularySHA256: String(repeating: "b", count: 64),
            vocabularyFile: "fixture.json", lowercase: true, stripAccents: true, maximumSequenceLength: maximumSequenceLength, truncation: truncation,
            clsToken: "[CLS]", separatorToken: "[SEP]", paddingToken: "[PAD]", unknownToken: "[UNK]",
            queryPrefix: "query: ", documentPrefix: "passage: ", inputIDsFeature: "ids", attentionMaskFeature: "mask",
            tokenTypeIDsFeature: nil, outputFeature: "hidden", pooling: pooling, normalizeL2: true)
    }
    private struct FakeProvider: SemanticEmbeddingProviding {
        var modelIdentifier = "test.fake"
        var modelVersion = "1"
        var embeddingDimension = 3
        var shouldFail = false
        var tokenizerFingerprint = String(repeating: "1", count: 64)
        var vocabularySHA256 = String(repeating: "2", count: 64)

        func embedding(for text: String) async throws -> [Float] {
            if shouldFail { throw TestError.modelUnavailable }
            let bytes = Array(text.utf8)
            return (0..<embeddingDimension).map { offset in
                Float(bytes.enumerated().filter { $0.offset % embeddingDimension == offset }.reduce(0) { $0 + Int($1.element) } % 101)
            }
        }
    }

    private enum TestError: Error { case modelUnavailable }

    private struct CancelledRetriever: SpeciesCandidateRetrieving {
        func retrieve(query: String, documents: [SpeciesSearchDocument], limit: Int) async throws -> [RetrievedSpeciesCandidate] {
            throw CancellationError()
        }
    }

    private func pack() async throws -> OfflineIdentificationPack {
        try await TestResources.catalogRepository(resourceResolutionMode: .bundleThenDevelopmentSource, access: .experimentalDevelopment).loadPack(id: .caribbean)
    }

    private func index(
        documents: [SpeciesSearchDocument],
        pack: OfflineIdentificationPackMetadata,
        provider: FakeProvider,
        modelVersion: String? = nil,
        packVersion: Int? = nil,
        catalogueFingerprint: String? = nil,
        vectors: [[Float]]? = nil,
        tokenizerIdentifier: String? = nil,
        preprocessingIdentifier: String? = nil,
        tokenizerFingerprint: String? = nil,
        vocabularySHA256: String? = nil
    ) async throws -> SpeciesEmbeddingIndex {
        let generated = try await provider.embeddings(for: documents.map(\.combinedText))
        return SpeciesEmbeddingIndex(
            metadata: SpeciesEmbeddingIndexMetadata(
                modelIdentifier: provider.modelIdentifier,
                modelVersion: modelVersion ?? provider.modelVersion,
                embeddingDimension: provider.embeddingDimension,
                searchDocumentSchemaVersion: SpeciesSearchDocument.schemaVersion,
                documentFingerprint: catalogueFingerprint ?? SpeciesSearchDocument.catalogueFingerprint(documents),
                packID: pack.id,
                packVersion: packVersion ?? pack.packVersion,
                tokenizerIdentifier: tokenizerIdentifier ?? provider.tokenizerIdentifier,
                preprocessingIdentifier: preprocessingIdentifier ?? provider.preprocessingIdentifier,
                tokenizerFingerprint: tokenizerFingerprint ?? provider.tokenizerFingerprint,
                vocabularySHA256: vocabularySHA256 ?? provider.vocabularySHA256
            ),
            records: zip(documents, vectors ?? generated).map {
                SpeciesEmbeddingRecord(speciesID: $0.speciesID, documentFingerprint: $0.fingerprint, vector: $1)
            }
        )
    }

    private func artifactLocations(missing: String? = nil) throws -> SemanticArtifactLocations {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        func artifact(_ name: String) throws -> URL {
            let url = directory.appendingPathComponent(name)
            if missing != name { try Data().write(to: url) }
            return url
        }
        return try SemanticArtifactLocations(
            contractURL: artifact("contract.json"), compiledModelURL: artifact("model.mlmodelc"),
            vocabularyURL: artifact("vocab.json"), indexURL: artifact("index.json")
        )
    }

    private func fallbackMetric(missing: String) async throws -> SemanticRetrievalMetrics? {
        let pack = try await pack()
        let documents = pack.profiles.map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()
        let semanticIndex = try await index(documents: documents, pack: pack.metadata, provider: provider)
        let diagnostics = SemanticDiagnosticsStore()
        _ = try await ExperimentalSemanticRetriever(
            pack: pack.metadata, locations: artifactLocations(missing: missing),
            runtime: SemanticRetrievalRuntime(provider: provider, index: semanticIndex),
            fallback: BM25SpeciesCandidateRetriever(), diagnostics: diagnostics
        ).retrieve(query: "private animal description", documents: documents, limit: 3)
        return await diagnostics.latest
    }

    func testFakeProviderIsDeterministicAndSupportsBatching() async throws {
        let provider = FakeProvider()
        let first = try await provider.embedding(for: "striped reef fish")
        let second = try await provider.embedding(for: "striped reef fish")
        XCTAssertEqual(first, second)
        let batch = try await provider.embeddings(for: ["one", "two"])
        let expected = [try await provider.embedding(for: "one"), try await provider.embedding(for: "two")]
        XCTAssertEqual(batch, expected)
    }

    func testCosineSimilarityOrderingAndUnsafeInputs() {
        let exact = CosineSimilarity.score([1, 0], [1, 0])
        let diagonal = CosineSimilarity.score([1, 0], [1, 1])
        XCTAssertGreaterThan(try XCTUnwrap(exact), try XCTUnwrap(diagonal))
        XCTAssertNil(CosineSimilarity.score([1], [1, 2]))
        XCTAssertNil(CosineSimilarity.score([0, 0], [1, 2]))
        XCTAssertNil(CosineSimilarity.score([Float.nan], [1]))
    }

    func testCompatibilityRejectsStaleFingerprintWrongModelAndWrongPackVersions() async throws {
        let pack = try await pack()
        let documents = pack.profiles.map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()

        let stale = try await index(documents: documents, pack: pack.metadata, provider: provider, catalogueFingerprint: "stale")
        XCTAssertThrowsError(try stale.validate(provider: provider, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .documentFingerprintMismatch(speciesID: nil))
        }
        let wrongModel = try await index(documents: documents, pack: pack.metadata, provider: provider, modelVersion: "old")
        XCTAssertThrowsError(try wrongModel.validate(provider: provider, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .modelVersionMismatch)
        }
        let wrongPack = try await index(documents: documents, pack: pack.metadata, provider: provider, packVersion: pack.metadata.packVersion - 1)
        XCTAssertThrowsError(try wrongPack.validate(provider: provider, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .packVersionMismatch)
        }
    }

    func testSemanticRetrieverOrdersSyntheticCandidates() async throws {
        let pack = try await pack()
        let documents = Array(pack.profiles.prefix(3)).map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider(embeddingDimension: 2)
        let query = "horizontal"
        let queryVector = try await provider.embedding(for: query)
        let perpendicular: [Float] = [-queryVector[1], queryVector[0]]
        let vectors = [perpendicular, queryVector, queryVector.map { -$0 }]
        let semanticIndex = try await index(documents: documents, pack: pack.metadata, provider: provider, vectors: vectors)
        let result = try await SemanticCandidateRetriever(provider: provider, index: semanticIndex, packMetadata: pack.metadata)
            .retrieve(query: query, documents: documents, limit: 3)
        XCTAssertEqual(result.map(\.speciesID), [documents[1].speciesID, documents[0].speciesID, documents[2].speciesID])
        XCTAssertTrue(result.allSatisfy { $0.evidence == .semantic })
    }

    func testSemanticModelFailureFallsBackToLexicalRetriever() async throws {
        let pack = try await pack()
        let documents = pack.profiles.map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let working = FakeProvider()
        let semanticIndex = try await index(documents: documents, pack: pack.metadata, provider: working)
        let failing = FakeProvider(shouldFail: true)
        let primary = SemanticCandidateRetriever(provider: failing, index: semanticIndex, packMetadata: pack.metadata)
        let retriever = FallbackSpeciesCandidateRetriever(primary: primary)
        let result = try await retriever.retrieve(query: "Spotted Eagle Ray", documents: documents, limit: 3)
        XCTAssertEqual(result.first?.speciesID, pack.profiles.first { $0.commonName == "Spotted Eagle Ray" }?.id)
        XCTAssertEqual(result.first?.evidence, .exactName)
    }

    func testValidationRejectsZeroVectorsAndUnknownSpecies() async throws {
        let pack = try await pack()
        let documents = Array(pack.profiles.prefix(2)).map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()
        let zero = try await index(documents: documents, pack: pack.metadata, provider: provider,
                                   vectors: [[0, 0, 0], [1, 0, 0]])
        XCTAssertThrowsError(try zero.validate(provider: provider, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .invalidVector(speciesID: documents[0].speciesID))
        }
        let valid = try await index(documents: documents, pack: pack.metadata, provider: provider)
        let unknownID = UUID()
        let unknown = SpeciesEmbeddingIndex(metadata: valid.metadata, records: valid.records + [
            .init(speciesID: unknownID, documentFingerprint: "unknown", vector: [1, 0, 0])
        ])
        XCTAssertThrowsError(try unknown.validate(provider: provider, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .unknownEmbedding(speciesID: unknownID))
        }
    }

    func testWordPieceContractAppliesPrefixTruncationMaskAndPadding() throws {
        // As in BERT, the colon of the "query: " prefix is a token of its own.
        let vocabulary = ["[PAD]": 0, "[UNK]": 1, "[CLS]": 2, "[SEP]": 3, "query": 4, "cafe": 5, "fish": 6, ":": 7]
        let contract = try semanticContract().binding(to: vocabulary)
        let tokenizer = try WordPieceTokenizer(data: JSONEncoder().encode(vocabulary), contract: contract)
        let encoded = tokenizer.encode("CAFÉ")
        XCTAssertEqual(encoded.ids, [2, 4, 7, 5, 3, 0])
        XCTAssertEqual(encoded.mask, [1, 1, 1, 1, 1, 0])
    }

    /// The expected words come from the pinned fast tokenizer's BertNormalizer and
    /// BertPreTokenizer (Tools/SemanticSearch/write_tokenizer_parity_fixture.py), so this
    /// checks Swift against the model's own tokenizer, not only against the Python mirror.
    func testBasicTokenizationMatchesThePinnedBertTokenizer() throws {
        let fixture = try JSONDecoder().decode(TokenizerFixture.self, from: Data(contentsOf: TestResources.fixture(named: "TokenizerParity.v2")))
        XCTAssertGreaterThanOrEqual(fixture.basicTokenCases.count, 20)
        for basic in fixture.basicTokenCases {
            XCTAssertEqual(WordPieceTokenizer.basicTokens(basic.text, lowercase: fixture.contract.lowercase, stripAccents: fixture.contract.stripAccents),
                           basic.tokens, basic.text.debugDescription)
        }
    }

    /// Swift's digests must equal Python's `canonical_json` byte for byte. The real MiniLM
    /// vocabulary holds "/" and "##/", and its contract's tokenizer identifier holds "/", which
    /// JSONEncoder escaped as "\/": every provisioned artifact was rejected as a malformed
    /// vocabulary. The expected digests come from build_embedding_index.py.
    func testFingerprintsMatchPythonForSlashesQuotesControlsAndNonASCII() throws {
        let fixtureData = try Data(contentsOf: TestResources.fixture(named: "TokenizerParity.v2"))
        var contractObject = try XCTUnwrap((try JSONSerialization.jsonObject(with: fixtureData) as? [String: Any])?["contract"] as? [String: Any])
        contractObject["tokenizerIdentifier"] = "sentence-transformers/all-MiniLM-L6-v2@c9745ed1d9f207416be6d2e6f8de32d1f16199bf:BertWordPiece"
        let contract = try JSONDecoder().decode(SemanticModelArtifactContract.self,
                                                from: try JSONSerialization.data(withJSONObject: contractObject))
        let vocabulary: [String: Int] = [
            "[PAD]": 0, "[UNK]": 1, "[CLS]": 2, "[SEP]": 3, "/": 4, "##/": 5, "a\"b": 6, "back\\slash": 7,
            "\u{01}": 8, "\t": 9, "\u{7F}": 10, "é": 11, "\u{2028}": 12, "z": 13, "\u{1F420}": 14, "ﬁ": 15,
        ]
        let identities = try FingerprintContract.identities(contract: contract, vocabulary: vocabulary)
        XCTAssertEqual(identities.vocabularySHA256, "29e930138c501460fdc5b8f35472cfa295cef49432c4606191cada6774095c7e")
        XCTAssertEqual(identities.tokenizerFingerprint, "c2bc3531411bf13c15693cff7f0d865a5d6af029c9aa9218be1d39128001caf2")
        XCTAssertEqual(FingerprintContract.pythonJSONString("a/b\"\\\n\u{01}é"), "\"a/b\\\"\\\\\\n\\u0001é\"")
    }

    func testWordPieceTokenizerExactlyMatchesSharedPythonParityFixture() throws {
        let url = try TestResources.fixture(named: "TokenizerParity.v2")
        let fixture = try JSONDecoder().decode(TokenizerFixture.self, from: Data(contentsOf: url))
        let vocabularyData = try JSONEncoder().encode(fixture.vocabulary)
        let sharedIdentities = try FingerprintContract.identities(contract: fixture.contract, vocabulary: fixture.vocabulary)
        XCTAssertEqual(sharedIdentities.vocabularySHA256, fixture.contract.vocabularySHA256)
        XCTAssertEqual(sharedIdentities.tokenizerFingerprint, fixture.contract.tokenizerFingerprint)
        for fixtureCase in fixture.cases {
            let base = fixture.contract
            let contract = SemanticModelArtifactContract(contractVersion: base.contractVersion,
                modelIdentifier: base.modelIdentifier, modelVersion: base.modelVersion,
                embeddingDimension: base.embeddingDimension, tokenizerIdentifier: base.tokenizerIdentifier,
                preprocessingIdentifier: base.preprocessingIdentifier, tokenizerFingerprint: base.tokenizerFingerprint,
                vocabularySHA256: base.vocabularySHA256, vocabularyFile: base.vocabularyFile,
                lowercase: base.lowercase, stripAccents: base.stripAccents,
                maximumSequenceLength: base.maximumSequenceLength, truncation: fixtureCase.truncation,
                clsToken: base.clsToken, separatorToken: base.separatorToken, paddingToken: base.paddingToken,
                unknownToken: base.unknownToken, queryPrefix: base.queryPrefix, documentPrefix: base.documentPrefix,
                inputIDsFeature: base.inputIDsFeature, attentionMaskFeature: base.attentionMaskFeature,
                tokenTypeIDsFeature: base.tokenTypeIDsFeature, outputFeature: base.outputFeature,
                pooling: base.pooling, normalizeL2: base.normalizeL2)
            let result = try WordPieceTokenizer(data: vocabularyData, contract: contract.binding(to: fixture.vocabulary))
                .encode(fixtureCase.text, document: fixtureCase.document)
            XCTAssertEqual(result.ids, fixtureCase.inputIDs, fixtureCase.name)
            XCTAssertEqual(result.mask, fixtureCase.attentionMask, fixtureCase.name)
        }
    }

#if canImport(CoreML)
    func testExactCoreMLOutputShapesAndPooling() throws {
        func set(_ array: MLMultiArray, _ indices: [Int], _ value: Float) {
            array[indices.map { NSNumber(value: $0) }] = NSNumber(value: value)
        }
        let vectorContract = semanticContract(embeddingDimension: 2, pooling: .modelOutput)
        let vector = try MLMultiArray(shape: [NSNumber(value: 1), NSNumber(value: 2)], dataType: .float32)
        set(vector, [0, 0], 3); set(vector, [0, 1], 4)
        XCTAssertEqual(try CoreMLSemanticEmbeddingProvider.pool(vector, mask: [], contract: vectorContract), [0.6, 0.8])

        let clsContract = semanticContract(maximumSequenceLength: 3, embeddingDimension: 2, pooling: .cls)
        let tokens = try MLMultiArray(shape: [1, 3, 2].map { NSNumber(value: $0) }, dataType: .float16)
        set(tokens, [0, 0, 0], 3); set(tokens, [0, 0, 1], 4)
        set(tokens, [0, 1, 0], 100); set(tokens, [0, 1, 1], 100)
        XCTAssertEqual(try CoreMLSemanticEmbeddingProvider.pool(tokens, mask: [1, 1, 0], contract: clsContract), [0.6, 0.8])

        let meanContract = semanticContract(maximumSequenceLength: 3, embeddingDimension: 2, pooling: .meanMasked)
        let mean = try MLMultiArray(shape: [1, 3, 2].map { NSNumber(value: $0) }, dataType: .float32)
        set(mean, [0, 0, 0], 1); set(mean, [0, 0, 1], 0)
        set(mean, [0, 1, 0], 0); set(mean, [0, 1, 1], 1)
        set(mean, [0, 2, 0], 20); set(mean, [0, 2, 1], 20)
        let rootHalf = Float(1 / sqrt(2.0))
        let pooled = try CoreMLSemanticEmbeddingProvider.pool(mean, mask: [1, 1, 0], contract: meanContract)
        XCTAssertEqual(pooled[0], rootHalf, accuracy: 0.0001)
        XCTAssertEqual(pooled[1], rootHalf, accuracy: 0.0001)
    }

    func testCoreMLOutputRejectsTransposeWrongDimensionsRankAndType() throws {
        let contract = semanticContract(maximumSequenceLength: 3, embeddingDimension: 2)
        for shape in [[1, 2, 3], [1, 4, 2], [1, 3, 4], [3, 2], [1, 1, 3, 2]] {
            let array = try MLMultiArray(shape: shape.map { NSNumber(value: $0) }, dataType: .float32)
            XCTAssertThrowsError(try CoreMLSemanticEmbeddingProvider.pool(array, mask: [1, 1, 1], contract: contract)) {
                XCTAssertEqual($0 as? SemanticArtifactDiagnostic, .invalidModelOutputShape)
            }
        }
        let unsupported = try MLMultiArray(shape: [1, 3, 2].map { NSNumber(value: $0) }, dataType: .double)
        XCTAssertThrowsError(try CoreMLSemanticEmbeddingProvider.pool(unsupported, mask: [1, 1, 1], contract: contract)) {
            XCTAssertEqual($0 as? SemanticArtifactDiagnostic, .unsupportedModelOutputDataType)
        }
    }
#endif

    func testCancellationDoesNotStartFallback() async throws {
        let retriever = FallbackSpeciesCandidateRetriever(primary: CancelledRetriever())
        do {
            _ = try await retriever.retrieve(query: "ignored", documents: [], limit: 1)
            XCTFail("Expected cancellation")
        } catch is CancellationError { }
    }

    func testTokenizerAndPreprocessingMismatchesAreTyped() async throws {
        let pack = try await pack()
        let documents = Array(pack.profiles.prefix(2)).map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()
        let tokenizer = try await index(documents: documents, pack: pack.metadata, provider: provider, tokenizerIdentifier: "stale")
        XCTAssertThrowsError(try tokenizer.validate(provider: provider, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .tokenizerMismatch)
        }
        let preprocessing = try await index(documents: documents, pack: pack.metadata, provider: provider, preprocessingIdentifier: "stale")
        XCTAssertThrowsError(try preprocessing.validate(provider: provider, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .preprocessingMismatch)
        }
    }

    func testVerifiedFingerprintCompatibilityAndVocabularyMismatch() async throws {
        let pack = try await pack()
        let documents = Array(pack.profiles.prefix(2)).map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()
        let matching = try await index(documents: documents, pack: pack.metadata, provider: provider)
        XCTAssertNoThrow(try matching.validate(provider: provider, pack: pack.metadata, documents: documents))

        let differentVocabulary = FakeProvider(vocabularySHA256: String(repeating: "3", count: 64))
        XCTAssertThrowsError(try matching.validate(provider: differentVocabulary, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .vocabularyMismatch)
        }
        let changedPreprocessing = FakeProvider(tokenizerFingerprint: String(repeating: "4", count: 64))
        XCTAssertThrowsError(try matching.validate(provider: changedPreprocessing, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .tokenizerFingerprintMismatch)
        }
    }

    func testMissingAndMalformedIndexFingerprintsAreRejected() async throws {
        let pack = try await pack()
        let documents = Array(pack.profiles.prefix(1)).map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()
        let malformed = try await index(documents: documents, pack: pack.metadata, provider: provider,
                                        tokenizerFingerprint: "not-a-sha256")
        XCTAssertThrowsError(try malformed.validate(provider: provider, pack: pack.metadata, documents: documents)) {
            XCTAssertEqual($0 as? SemanticIndexError, .malformedTokenizerFingerprint)
        }
        let encoded = try JSONEncoder().encode(malformed)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        var metadata = try XCTUnwrap(object["metadata"] as? [String: Any]); metadata.removeValue(forKey: "vocabularySHA256")
        object["metadata"] = metadata
        XCTAssertThrowsError(try JSONDecoder().decode(SpeciesEmbeddingIndex.self,
            from: JSONSerialization.data(withJSONObject: object)))
    }

    func testVocabularyIntegrityAndCacheIdentityAreFingerprintBound() throws {
        let vocabularyA = ["[PAD]": 0, "[UNK]": 1, "[CLS]": 2, "[SEP]": 3, "query": 4]
        let contractA = try semanticContract().binding(to: vocabularyA)
        _ = try WordPieceTokenizer(data: JSONEncoder().encode(vocabularyA), contract: contractA)
        var vocabularyB = vocabularyA; vocabularyB["query"] = 9
        XCTAssertThrowsError(try WordPieceTokenizer(data: JSONEncoder().encode(vocabularyB), contract: contractA)) {
            XCTAssertEqual($0 as? SemanticArtifactDiagnostic, .malformedTokenizer)
        }
        let contractB = try semanticContract().binding(to: vocabularyB)
        XCTAssertNotEqual(contractA.vocabularySHA256, contractB.vocabularySHA256)
        XCTAssertNotEqual(contractA.tokenizerFingerprint, contractB.tokenizerFingerprint)
        XCTAssertNotEqual(contractA.cacheIdentity, contractB.cacheIdentity)
    }

    func testExplicitExperimentalSelectionFallsBackWhenBundleAssetsAreMissing() async throws {
        let pack = try await pack()
        let diagnostics = SemanticDiagnosticsStore()
        let result = try await ConfiguredDescriptionSearchEngine(selection: .experimentalCoreML,
            bundle: TestResources.productionBundle, diagnostics: diagnostics)
            .search(description: "Spotted Eagle Ray", pack: pack)
        XCTAssertEqual(result.candidates.first?.profile.commonName, "Spotted Eagle Ray")
        // BM25 answered, so the missing artifacts were never needed.
        let answered = await diagnostics.latest
        XCTAssertEqual(answered?.fallbackOutcome, .notNeeded)
        XCTAssertNil(answered?.fallbackReason)
        // BM25 ranks nothing: the fallback looks for the artifacts, finds none, and keeps BM25's empty result.
        let empty = try await ConfiguredDescriptionSearchEngine(selection: .experimentalCoreML,
            bundle: TestResources.productionBundle, diagnostics: diagnostics)
            .search(description: unmatched, pack: pack)
        XCTAssertTrue(empty.candidates.isEmpty)
        let metric = await diagnostics.latest
        XCTAssertEqual(metric?.requestedEngine, .experimentalCoreML)
        XCTAssertEqual(metric?.actualEngine, .productionBM25)
        XCTAssertEqual(metric?.fallbackOutcome, .unavailable)
        XCTAssertNotNil(metric?.fallbackReason)
    }

    func testProductionBM25SelectionDoesNotReportSemanticExecution() async throws {
        let pack = try await pack()
        let diagnostics = SemanticDiagnosticsStore()
        let result = try await ConfiguredDescriptionSearchEngine(selection: .productionBM25, diagnostics: diagnostics)
            .search(description: "Spotted Eagle Ray", pack: pack)
        XCTAssertEqual(result.candidates.first?.profile.commonName, "Spotted Eagle Ray")
        let metric = await diagnostics.latest
        XCTAssertNil(metric)
    }

    func testMissingContractFallbackIsReported() async throws {
        let metric = try await fallbackMetric(missing: "contract.json")
        XCTAssertEqual(metric?.fallbackReason, .missingContract("contract.json"))
    }

    func testMissingModelFallbackIsReported() async throws {
        let metric = try await fallbackMetric(missing: "model.mlmodelc")
        XCTAssertEqual(metric?.fallbackReason, .missingModel("model.mlmodelc"))
    }

    func testMissingVocabularyFallbackIsReported() async throws {
        let metric = try await fallbackMetric(missing: "vocab.json")
        XCTAssertEqual(metric?.fallbackReason, .missingTokenizer("vocab.json"))
    }

    func testMissingIndexFallbackIsReported() async throws {
        let metric = try await fallbackMetric(missing: "index.json")
        XCTAssertEqual(metric?.fallbackReason, .missingIndex("index.json"))
    }

    func testIncompatibleIndexFallbackIsReported() async throws {
        let pack = try await pack()
        let documents = pack.profiles.map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()
        let stale = try await index(documents: documents, pack: pack.metadata, provider: provider, modelVersion: "stale")
        let diagnostics = SemanticDiagnosticsStore()
        _ = try await ExperimentalSemanticRetriever(pack: pack.metadata, locations: artifactLocations(),
            runtime: SemanticRetrievalRuntime(provider: provider, index: stale), fallback: BM25SpeciesCandidateRetriever(), diagnostics: diagnostics)
            .retrieve(query: "ray", documents: documents, limit: 2)
        let metric = await diagnostics.latest
        XCTAssertEqual(metric?.fallbackReason, .incompatibleIndex(.modelVersionMismatch))
    }

    func testVocabularyMismatchFallsBackAndNeverReportsSemanticExecution() async throws {
        let pack = try await pack()
        let documents = pack.profiles.map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()
        let stale = try await index(documents: documents, pack: pack.metadata, provider: provider,
                                    vocabularySHA256: String(repeating: "9", count: 64))
        let diagnostics = SemanticDiagnosticsStore()
        _ = try await ExperimentalSemanticRetriever(pack: pack.metadata, locations: artifactLocations(),
            runtime: SemanticRetrievalRuntime(provider: provider, index: stale), fallback: BM25SpeciesCandidateRetriever(), diagnostics: diagnostics)
            .retrieve(query: "ray", documents: documents, limit: 2)
        let metric = await diagnostics.latest
        XCTAssertEqual(metric?.actualEngine, .productionBM25)
        XCTAssertEqual(metric?.fallbackReason, .incompatibleIndex(.vocabularyMismatch))
        XCTAssertFalse(metric?.queryCacheHit ?? true)
    }

    func testValidFakeRuntimeReportsSemanticInferenceAndNoRawQuery() async throws {
        let pack = try await pack()
        let documents = pack.profiles.map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let provider = FakeProvider()
        let semanticIndex = try await index(documents: documents, pack: pack.metadata, provider: provider)
        let diagnostics = SemanticDiagnosticsStore()
        let rawQuery = "SECRET raw user description"
        _ = try await ExperimentalSemanticRetriever(pack: pack.metadata, locations: artifactLocations(),
            runtime: SemanticRetrievalRuntime(provider: provider, index: semanticIndex), fallback: BM25SpeciesCandidateRetriever(), diagnostics: diagnostics)
            .retrieve(query: rawQuery, documents: documents, limit: 2)
        let recorded = await diagnostics.latest
        let metric = try XCTUnwrap(recorded)
        XCTAssertEqual(metric.requestedEngine, .experimentalCoreML)
        XCTAssertEqual(metric.actualEngine, .experimentalCoreML)
        XCTAssertNil(metric.fallbackReason)
        XCTAssertEqual(metric.modelIdentity, "test.fake:1")
        let recordedStrings = [metric.modelIdentity, metric.tokenizerIdentity, metric.preprocessingIdentity,
                               Optional(metric.packIdentity), metric.fallbackReason.map(\.description)].compactMap { $0 }
        XCTAssertFalse(recordedStrings.contains(rawQuery))
    }

    /// Returns one fixed query vector and counts embedding calls; shares FakeProvider's identity
    /// so indexes built for FakeProvider validate against it.
    private final class CountingProvider: SemanticEmbeddingProviding, @unchecked Sendable {
        let modelIdentifier = "test.fake", modelVersion = "1", embeddingDimension = 3
        let tokenizerFingerprint = String(repeating: "1", count: 64)
        let vocabularySHA256 = String(repeating: "2", count: 64)
        let queryVector: [Float]
        private let lock = NSLock()
        private var count = 0
        var calls: Int { lock.withLock { count } }
        init(queryVector: [Float]) { self.queryVector = queryVector }
        func embedding(for text: String) async throws -> [Float] {
            lock.withLock { count += 1 }
            return queryVector
        }
    }

    /// An experimental engine over the Caribbean development pack whose index puts `target`
    /// at cosine 1 with the query vector [1, 0, 0] and every other species at cosine 0.
    private func fallbackEngine(target: UUID?, queryVector: [Float] = [1, 0, 0], modelVersion: String? = nil)
        async throws -> (ConfiguredDescriptionSearchEngine, CountingProvider, SemanticDiagnosticsStore, OfflineIdentificationPack) {
        let pack = try await pack()
        let documents = pack.profiles.map { SpeciesSearchDocumentBuilder().document(from: $0, pack: pack.metadata) }
        let vectors = documents.map { $0.speciesID == target ? [Float(1), 0, 0] : [Float(0), 1, 0] }
        let semanticIndex = try await index(documents: documents, pack: pack.metadata, provider: FakeProvider(),
                                            modelVersion: modelVersion, vectors: vectors)
        let provider = CountingProvider(queryVector: queryVector)
        let diagnostics = SemanticDiagnosticsStore()
        let locations = try artifactLocations()
        let engine = ConfiguredDescriptionSearchEngine(selection: .experimentalCoreML,
            runtime: SemanticRetrievalRuntime(provider: provider, index: semanticIndex), diagnostics: diagnostics,
            locateArtifacts: { _ in locations })
        return (engine, provider, diagnostics, pack)
    }

    /// Three meaningful words BM25 cannot match, so it ranks nothing.
    private let unmatched = "zorblat quinnex vardaph"

    func testExperimentalSearchReturnsBM25UnchangedWithoutEmbeddingWhenBM25RanksCandidates() async throws {
        let (engine, provider, diagnostics, pack) = try await fallbackEngine(target: nil)
        for description in ["Spotted Eagle Ray", "small yellow fish with a black spot near the tail on the reef"] {
            let lexical = try await HybridDescriptionSearchEngine().search(description: description, pack: pack)
            XCTAssertFalse(lexical.candidates.isEmpty, description)
            let result = try await engine.search(description: description, pack: pack)
            XCTAssertEqual(result.retrievedSpeciesIDs, lexical.retrievedSpeciesIDs)
            XCTAssertEqual(result.candidates.map(\.profile.id), lexical.candidates.map(\.profile.id))
            XCTAssertEqual(result.candidates.map(\.score), lexical.candidates.map(\.score))
            XCTAssertEqual(result.candidates.map(\.informationLevel), lexical.candidates.map(\.informationLevel))
        }
        XCTAssertEqual(provider.calls, 0, "the query is never embedded when BM25 ranks candidates")
        let recorded = await diagnostics.latest
        let metric = try XCTUnwrap(recorded)
        XCTAssertEqual(metric.fallbackOutcome, .notNeeded)
        XCTAssertEqual(metric.actualEngine, .productionBM25)
        XCTAssertNil(metric.fallbackReason)
    }

    func testFallbackShowsOnlySimilarityResultsAboveTheCutoffAsLimited() async throws {
        let pack = try await pack()
        let target = try XCTUnwrap(pack.profiles.first)
        let (engine, provider, diagnostics, _) = try await fallbackEngine(target: target.id)
        let lexical = try await HybridDescriptionSearchEngine().search(description: unmatched, pack: pack)
        XCTAssertTrue(lexical.candidates.isEmpty, "BM25 must rank nothing for this description")
        let result = try await engine.search(description: unmatched, pack: pack)
        XCTAssertEqual(provider.calls, 1)
        // Every other species sits at cosine 0, below the frozen cutoff, so only the target shows.
        XCTAssertEqual(result.candidates.map(\.profile.id), [target.id])
        let candidate = try XCTUnwrap(result.candidates.first)
        XCTAssertEqual(candidate.informationLevel, .limited)
        XCTAssertLessThanOrEqual(candidate.score, LocalRankingWeights.limitedConfidenceCap)
        XCTAssertTrue(candidate.matchedEvidence.contains(LocalRankingWeights.similarityClue))
        let recorded = await diagnostics.latest
        let metric = try XCTUnwrap(recorded)
        XCTAssertEqual(metric.fallbackOutcome, .served)
        XCTAssertEqual(metric.actualEngine, .experimentalCoreML)
    }

    func testFallbackBelowTheCutoffKeepsTheEmptyBM25Result() async throws {
        let pack = try await pack()
        let target = try XCTUnwrap(pack.profiles.first)
        // The target's cosine is just under the frozen cutoff; every other species is at 0.
        let cutoff = Float(LocalRankingWeights().semanticFallbackCosine) - 0.01
        let (engine, provider, diagnostics, _) = try await fallbackEngine(target: target.id,
            queryVector: [cutoff, 0, (1 - cutoff * cutoff).squareRoot()])
        let result = try await engine.search(description: unmatched, pack: pack)
        XCTAssertEqual(provider.calls, 1)
        XCTAssertTrue(result.candidates.isEmpty, "nothing reaches the cutoff, so nothing is shown")
        let recorded = await diagnostics.latest
        let metric = try XCTUnwrap(recorded)
        XCTAssertEqual(metric.fallbackOutcome, .nothingAboveCutoff)
        XCTAssertEqual(metric.actualEngine, .productionBM25)
    }

    func testFallbackIsNotAttemptedForADomainContradiction() async throws {
        let pack = try await pack()
        let (engine, provider, diagnostics, _) = try await fallbackEngine(target: try XCTUnwrap(pack.profiles.first).id)
        let result = try await engine.search(description: "A spotted freshwater frog on sand, about 5 cm long.", pack: pack)
        XCTAssertTrue(result.candidates.isEmpty)
        XCTAssertEqual(provider.calls, 0)
        let recorded = await diagnostics.latest
        let metric = try XCTUnwrap(recorded)
        XCTAssertEqual(metric.fallbackOutcome, .notAttempted)
    }

    func testFailedSemanticFallbackLeavesTheBM25ResultUnchanged() async throws {
        let pack = try await pack()
        let (engine, _, diagnostics, _) = try await fallbackEngine(target: try XCTUnwrap(pack.profiles.first).id, modelVersion: "stale")
        let lexical = try await HybridDescriptionSearchEngine().search(description: unmatched, pack: pack)
        let result = try await engine.search(description: unmatched, pack: pack)
        XCTAssertEqual(result.retrievedSpeciesIDs, lexical.retrievedSpeciesIDs)
        XCTAssertTrue(result.candidates.isEmpty)
        let recorded = await diagnostics.latest
        let metric = try XCTUnwrap(recorded)
        XCTAssertEqual(metric.actualEngine, .productionBM25)
        XCTAssertEqual(metric.fallbackOutcome, .unavailable)
        XCTAssertEqual(metric.fallbackReason, .incompatibleIndex(.modelVersionMismatch))
    }
}
