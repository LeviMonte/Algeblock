//
//  ScratchPadView.swift
//  Algeblock
//
//  Somewhere to actually do the work. Finger or Pencil.
//

import SwiftUI
import PencilKit
import UIKit

struct ScratchPadView: View {
    let problem: MathProblem
    @Binding var drawing: PKDrawing
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView { ProblemCardView(problem: problem) }
                    .frame(maxHeight: 190)
                    .fixedSize(horizontal: false, vertical: true)
                ScratchCanvas(drawing: $drawing)
                    .background(Ink.sheet, in: .rect(cornerRadius: 20))
                    .padding(12)
            }
            .background(Ink.paper)
            .navigationTitle("Scratch paper")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear") { drawing = PKDrawing() }.disabled(drawing.strokes.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
        }
        // Drawing downward would otherwise drag the sheet closed.
        .interactiveDismissDisabled()
        .tint(Ink.mark)
    }
}

private struct ScratchCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing

    func makeUIView(context: Context) -> PKCanvasView {
        let v = PKCanvasView()
        v.drawingPolicy = .anyInput
        v.backgroundColor = .clear
        v.isOpaque = false
        // PencilKit flips black to white in dark mode by itself.
        v.tool = PKInkingTool(.pen, color: .black, width: 3)
        v.drawing = drawing
        v.delegate = context.coordinator
        return v
    }

    func updateUIView(_ v: PKCanvasView, context: Context) {
        // Only push changes that came from outside (Clear), or strokes in
        // progress would be interrupted.
        if v.drawing != drawing { v.drawing = drawing }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let parent: ScratchCanvas
        init(_ p: ScratchCanvas) { parent = p }
        func canvasViewDrawingDidChange(_ v: PKCanvasView) {
            guard v.drawing != parent.drawing else { return }
            parent.drawing = v.drawing
        }
    }
}
