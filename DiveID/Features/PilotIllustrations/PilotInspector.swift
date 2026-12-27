#if DEBUG
import SwiftUI

/// One candidate filling the screen: pinch to zoom, drag to move, double-tap to zoom or
/// reset. The controls sit above and below the picture, never over it.
struct PilotInspector: View {
    let pilots: [SpeciesIllustration]
    @Binding var selection: String
    let model: PilotReviewModel
    let name: (SpeciesIllustration) -> String
    @State private var zoom = PilotZoom()
    @Environment(\.dismiss) private var dismiss

    private var pilot: SpeciesIllustration? { pilots.first { $0.assetID == selection } }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: AppTheme.Spacing.m) {
                Button("Done") { dismiss() }.accessibilityIdentifier("pilotInspectorDone")
                Spacer(minLength: 0)
                if let pilot {
                    Text("\(pilot.pilot?.number ?? "") · \(name(pilot)) · r\(pilot.revision)")
                        .font(.headline).lineLimit(2).multilineTextAlignment(.center).accessibilityIdentifier("pilotInspectorTitle")
                }
                Spacer(minLength: 0)
                Button("Reset zoom") { withAnimation { zoom.reset() } }.disabled(!zoom.isZoomed).accessibilityIdentifier("pilotResetZoom")
            }
            .padding()
            if let pilot {
                PilotZoomArea(zoom: $zoom) {
                    SpeciesIllustrationView(species: pilot.speciesID, presentation: .fill)
                        .onLoad { model.record(pilot, $0, $1, on: .fullScreen) }
                }
                // Another animal is another view: no picture, zoom or drag carries over.
                .id(pilot.assetID)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(pilot.alternativeText)
                .accessibilityValue("Zoom \(Int(zoom.scale * 100)) percent")
                .accessibilityIdentifier("pilotInspectorPicture")
            }
            PilotControls(model: model)
            HStack {
                Button("Previous", systemImage: "chevron.left") { move(-1) }.disabled(pilots.neighbour(of: selection, -1) == nil)
                Spacer()
                Text("\(Int(zoom.scale * 100))%").font(.subheadline.monospacedDigit()).foregroundStyle(Color.appTextSecondary)
                Spacer()
                Button("Next", systemImage: "chevron.right") { move(1) }.disabled(pilots.neighbour(of: selection, 1) == nil).accessibilityIdentifier("pilotInspectorNext")
            }
            .labelStyle(.titleAndIcon)
            .padding()
        }
        // Larger than this, the title and buttons would leave no room for the picture.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .appScreenBackground()
        .onChange(of: selection) { zoom.reset() }
    }

    private func move(_ step: Int) {
        guard let next = pilots.neighbour(of: selection, step) else { return }
        zoom.reset()
        selection = next
    }
}

/// Applies `PilotZoom` to its content. The gestures are on the still frame, not the moving
/// picture, so their positions stay in one coordinate space.
private struct PilotZoomArea<Content: View>: View {
    @Binding var zoom: PilotZoom
    @ViewBuilder let content: Content
    @State private var pinchStart: PilotZoom?
    @State private var dragStart: (offset: CGSize, translation: CGSize)?
    // Unlike onEnded, these also turn false when the system interrupts a gesture. A start left
    // behind would block the next drag and make the next pinch jump.
    @GestureState private var isPinching = false
    @GestureState private var isDragging = false

    var body: some View {
        GeometryReader { space in
            let size = space.size
            Color.clear
                .overlay {
                    content.frame(width: size.width, height: size.height).scaleEffect(zoom.scale).offset(zoom.offset)
                        // Clipping hides the rest of a zoomed picture but would still let it take taps meant for the buttons.
                        .allowsHitTesting(false)
                }
                .clipped()
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { location in
                    withAnimation { if zoom.isZoomed { zoom.reset() } else { zoom.zoom(to: 3, about: fromCentre(location, size), in: size) } }
                }
                .gesture(pinch(size).simultaneously(with: drag(size)))
                .onChange(of: isPinching) { if !isPinching { pinchStart = nil } }
                .onChange(of: isDragging) { if !isDragging { dragStart = nil } }
                .onChange(of: size) { zoom.clamp(in: size) }
        }
    }

    private func pinch(_ size: CGSize) -> some Gesture {
        MagnifyGesture()
            .updating($isPinching) { _, state, _ in state = true }
            .onChanged { value in
                let start = pinchStart ?? zoom
                pinchStart = start
                dragStart = nil
                var next = start
                next.zoom(to: start.scale * value.magnification, about: fromCentre(value.startLocation, size), in: size)
                zoom = next
            }
    }

    private func drag(_ size: CGSize) -> some Gesture {
        DragGesture()
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                guard pinchStart == nil, zoom.isZoomed else { return }
                let start = dragStart ?? (zoom.offset, value.translation)
                dragStart = start
                zoom.pan(to: CGSize(width: start.offset.width + value.translation.width - start.translation.width,
                                    height: start.offset.height + value.translation.height - start.translation.height), in: size)
            }
    }

    private func fromCentre(_ point: CGPoint, _ size: CGSize) -> CGSize { CGSize(width: point.x - size.width / 2, height: point.y - size.height / 2) }
}
#endif
