import DiveID
import Foundation
import PhotoIndexBuilder

// Builds DiveID/Resources/IdentificationPacks/<pack>/PhotoIndex.bin (bundled) and
// Data/PhotoIndex/<pack>.json (its sidecar) from the approved
// reference photos archived in archive/legacy-species-images/.
// Run from the repository root:
//   swift run -c release photo-index [Global]
let packName = CommandLine.arguments.dropFirst().first ?? "Global"
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let packDirectory = root.appendingPathComponent("DiveID/Resources/IdentificationPacks/\(packName)")
let references = root.appendingPathComponent("archive/legacy-species-images/legacy_image_manifest.json")
let quarantine = root.appendingPathComponent("Data/PhotoIndex/Quarantine.json")
let policy = root.appendingPathComponent("Tools/SpeciesPhotos/photo_policy.json")

guard VisionFeaturePrint.isAvailable else {
    FileHandle.standardError.write(Data("photo-index needs macOS (Apple Vision).\n".utf8))
    exit(1)
}
do {
    let start = Date()
    let builder = try PhotoIndexBuilder(packDirectory: packDirectory, packID: packName.lowercased(), referencesURL: references, referencesRoot: root,
                                        policyURL: policy, quarantineURL: quarantine) { url in
        try VisionFeaturePrint.vector(imageData: Data(contentsOf: url))
    }
    let (index, sidecar) = try builder.build()
    try PhotoIndexBuilder.write(index, sidecar, index: packDirectory.appendingPathComponent("PhotoIndex.bin"),
                                sidecar: root.appendingPathComponent("Data/PhotoIndex/\(packName).json"))
    // The app checks its own feature prints against the index's first photo, so it carries that one.
    if let first = index.entries.first {
        let folder = packDirectory.appendingPathComponent("PhotoRecognition"), file = folder.appendingPathComponent(first.fileName)
        if !FileManager.default.fileExists(atPath: file.path) {
            let list = try JSONSerialization.jsonObject(with: Data(contentsOf: references)) as? [String: Any]
            let photo = (list?["images"] as? [[String: Any]])?.first { ($0["archivedPath"] as? String)?.hasSuffix("/" + first.fileName) == true }
            for old in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) { try FileManager.default.removeItem(at: old) }
            try FileManager.default.copyItem(at: root.appendingPathComponent(photo?["archivedPath"] as? String ?? ""), to: file)
            print("The photo the app checks itself with is now \(first.fileName). Credit it in DiveID/Core/Models/CatalogueAttribution.swift: "
                  + "\(photo?["attribution"] as? String ?? "?"), \(photo?["sourcePageURL"] as? String ?? "?")")
        }
    }
    print("Left out, in Data/PhotoIndex/Quarantine.json: \(builder.quarantined.count) photos.")
    let bytes = index.encoded().count
    print("Indexed \(index.entries.count) photos of \(index.coveredSpeciesIDs.count) species, \(index.dimension) dimensions, "
          + "request revision \(index.requestRevision), \(bytes.formatted()) bytes, in \(String(format: "%.1f", Date().timeIntervalSince(start))) s.")
    print("Catalogue content version: \(index.catalogueContentVersion)")
} catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
