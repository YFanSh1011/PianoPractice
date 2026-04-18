# CLAUDE.md — project guardrails

This file captures mistakes I've made more than once on this codebase and
bug patterns that recur. Read it before reaching for these tools again.

## Recurring mistakes

### 1. Custom overlay views for PDF highlights

**Symptom:** Rectangles drift when the user pans or zooms the PDF, or are
offset after horizontal scroll.

**Cause:** A sibling `UIView` drawing highlights converts page-space rects
to view-space on every scroll tick. The scroll-delegate hook into PDFKit's
internal `UIScrollView` is fragile — it breaks when PDFKit recreates the
scroll view on document reload.

**Fix:** Always use `PDFAnnotationSquare` attached to the in-memory
`PDFDocument`. PDFKit renders annotations natively as part of the page, so
scroll / zoom / rotation come for free. The on-disk PDF is never touched
(annotations are in-memory only).

**Places this was hit:**
- `PDFReaderView` (first fix, committed earlier).
- `FocusedPDFView` (left with the old pattern — drifted in drill screen
  and later in the Piece browse gallery). Fixed by rewriting to
  `PDFAnnotationSquare`.

**If you add another PDF highlight, skip straight to annotations.** Never
roll a custom `UIView` overlay with manual coordinate math.

### 2. SF Symbol names invented, not verified

**Symptom:** Console logs `No symbol named 'X' found in system symbol set`
on every render that touches that icon.

**Cause:** I composed names that sounded right
(`rectangle.dashed.badge.plus`) without checking they exist in the system
symbol set.

**Fix:** Only use names I've seen exist elsewhere in the codebase, or that
I can verify. When uncertain, fall back to a simple symbol that clearly
exists (`plus`, `checkmark`, `rectangle.dashed`).

**Safe symbols that exist and are in use:**
`rectangle.dashed`, `plus`, `plus.rectangle.on.rectangle`,
`rectangle.stack`, `checkmark`, `xmark`, `chevron.left.circle.fill`,
`chevron.right.circle.fill`, `metronome`, `play.fill`, `pencil`,
`target`, `music.note`, `forward.end.alt`, `trash`, `gearshape`,
`ellipsis.circle`, `arrow.uturn.backward`.

### 3. `.foregroundStyle(.accentColor)` breaks typing under Swift 6

**Symptom:** Compile error: `type 'ShapeStyle' has no member 'accentColor'`.

**Fix:** Wrap with `AnyShapeStyle`:
```swift
.foregroundStyle(cond ? AnyShapeStyle(Color.accentColor)
                      : AnyShapeStyle(HierarchicalShapeStyle.primary))
```

Only needed when the two branches produce different `ShapeStyle` types.
For a single-branch, `.foregroundStyle(Color.accentColor)` is fine.

### 4. Background `Task` spawned in `.onAppear` with no cancellation

**Symptom:** On-device memory creeps up across navigations; OOM kill
after several sessions.

**Cause:** `Task { while !Task.isCancelled { ... } }` started in
`.onAppear` but no matching `.onDisappear` cancellation. `Task.isCancelled`
is only set when something actually calls `.cancel()`, so an orphan task
loops forever and leaks everything it captures.

**Fix pattern:**
```swift
@State private var workTask: Task<Void, Never>?

.onAppear {
    workTask?.cancel()
    workTask = Task { ... }
}
.onDisappear {
    workTask?.cancel()
    workTask = nil
}
```

Applies to: beat-pulse animation, metronome scheduler, any periodic
refresh.

### 5. `layoutSubviews` → async `layout()` re-entry loop

**Symptom:** High CPU in a zoomed PDF view; sometimes thrashing.

**Cause:** `layoutSubviews` dispatches async work that itself calls
something that triggers `layoutSubviews` again (e.g. `pdfView.go(to:)`
which resets zoom).

**Fix:** Gate the dispatched work on a meaningful change (e.g. `bounds.size
!= lastSize`), not every layout pass.

### 6. `CAShapeLayer` with `bounds = .zero` is invisible

**Symptom:** Set `shapeLayer.path = somePath`; nothing appears on screen.
Gesture/callback runs fine, shapeLayer is added to a visible superlayer,
but the rectangle is nowhere to be found.

**Cause:** A `CAShapeLayer` with default `.zero` bounds has no valid
rendering viewport. The path is set but the layer's content rect is
empty; in practice Core Animation renders nothing. Setting
`masksToBounds = false` isn't enough.

**Fix:** If you must use `CAShapeLayer`, set `shapeLayer.frame = bounds`
in `layoutSubviews`. **Better:** for simple drag previews, skip
`CAShapeLayer` entirely — use a plain `UIView` child with
`backgroundColor` + `layer.borderColor` + `layer.borderWidth`, set its
`frame` on each pan-update. A `UIView` with a frame draws reliably;
it's what iOS does best. You lose the dashed-line aesthetic but gain
correctness.

### 7. Pan gestures on a container above PDFView are fragile

**Symptom:** One-finger drag on the PDF doesn't trigger your pan
gesture. No preview, no callback, nothing.

**Cause:** PDFView installs several recognizers internally (scroll
pan, selection long-press, tap). Even with our
`shouldRecognizeSimultaneouslyWith` returning true and PDFView's
scroll pan configured for 2+ touches, other internal recognizers can
claim the single-finger touch before our container-level recognizer
arbitrates.

**Fix:** Put the pan gesture on a SIBLING overlay view sitting ABOVE
the PDFView, with `isUserInteractionEnabled = true`. Then override
`point(inside:with:)` on the overlay to return `false` when
`event.allTouches.count > 1`, so multi-touch events skip the overlay
and reach PDFView's scroll directly:

```swift
override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    if let event, (event.allTouches?.count ?? 1) > 1 {
        return false   // pass through to PDFView below
    }
    return super.point(inside: point, with: event)
}
```

This is much more reliable than trying to win gesture-recognizer
arbitration with PDFKit's internals.

### 8. PDFKit annotations added programmatically don't always redraw

**Symptom:** After `page.addAnnotation(annot)`, the rectangle doesn't
appear until the user scrolls or zooms the PDF.

**Cause:** In `.singlePageContinuous` display mode, PDFKit's
auto-refresh after an annotation mutation is unreliable.

**Fix:** Call both `pdfView.layoutDocumentView()` and
`pdfView.setNeedsDisplay()` after annotation mutations, and
dispatch-async a second pair on the next run loop to catch the case
where the first pass beat PDFView's own initial layout.

### 9. Heavy synchronous work in async function without `autoreleasepool`

**Symptom:** Memory spikes on OCR across multi-page PDFs; OOM on older
iPads.

**Cause:** Rendering a PDF page to a bitmap produces a sizable `UIImage`.
Inside a loop that `await`s, Swift ARC releases the previous image at some
point, but NSObject/autorelease-pool bookkeeping can hold onto CG buffers
longer than expected — so memory climbs across iterations before falling.

**Fix pattern:** Do the synchronous work inside `autoreleasepool { ... }`,
push the whole loop onto a detached priority task, and `await Task.yield()`
between iterations:

```swift
await Task.detached(priority: .utility) {
    for pageIndex in 0..<pageCount {
        autoreleasepool {
            let image = render(page)
            performVisionRequest(image)
        }
        await Task.yield()
    }
}.value
```

Also: cap total work (e.g. `min(pageCount, 30)`) and prefer
`.fast` recognition level over `.accurate` when the inputs are short
numeric strings (bar numbers).

## Bug patterns to watch

### Auto-zoom / auto-anything feels "too aggressive"

When you auto-fit or auto-center on something, the user loses control over
what they're seeing. Default to the *least* aggressive option that still
accomplishes the job:
- Auto-*scroll* to center a region: fine.
- Auto-*zoom* to fit a region: almost always too much.

Let the user pinch-zoom if they want a closer look. Double-tap can
re-center. Don't hijack the scale factor by default.

### State that contradicts itself

If two `@Observable` booleans can both be true when they shouldn't, derive
one from the other. I had `segmentationModeActive: Bool` *and*
`editingPieceId: UUID?` that could drift. Now `browsingPieceId` is the
single source of truth and `PieceSurface` is derived from it.

Surface enums beat multiple booleans.

### Modal state leaking between invocations

When re-opening a sheet or re-entering a mode, explicitly clear stale
state: `state.activeExtensionSegmentId = nil`,
`state.lastDrawnAction = nil`, etc. A toast sticking around from a
previous session confuses the UI even when the underlying data is
correct.

### Segment-scoped work using `state.segment(for: id)` after mutation

Don't grab a `Segment` struct and mutate it — you're mutating a copy.
Always round-trip through `state.updateSegment(updatedCopy)` to persist
and trigger observers. If you need the fresh value after a mutation
elsewhere, re-query with `state.segment(for: id)`.

## Build / test facts

- Canonical destination: `-destination 'platform=iOS Simulator,name=iPad
  Pro 13-inch (M4)'`. macOS build fails on provisioning; don't try it.
- The Xcode project uses `PBXFileSystemSynchronizedRootGroup` — new
  `.swift` files under `Piano-Practice-Accompany/` are auto-discovered.
  Don't edit `project.pbxproj` to register files.
- `Info.plist` at the repo root is referenced by pbxproj. If it goes
  missing, the build fails; keep a minimal one around.
- Current branch is `feature/v1-roadmap-rewrite`. The v1 spec is in
  `resources/V1_Roadmap.md`; addendums sit alongside it.
