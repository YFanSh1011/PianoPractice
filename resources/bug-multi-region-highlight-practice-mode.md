# Multi-Region Segments — Only First Region Highlighted in Practice Mode

**Type:** Bug
**Reporter:** developer (self-reported while practicing)
**Priority:** high — breaks cross-system phrase practice, which was a named v1 use case
**Status:** ready for engineering

## Problem

Multi-region segments (a phrase that spans two or more non-contiguous rectangles — e.g. a line that wraps from the end of one system to the start of the next) are rendered correctly in **edit mode** but not in **practice/drill mode**. During practice, only the region the user is currently navigated to is drawn on the PDF; the other regions of the same segment are invisible.

This defeats the purpose of multi-region segments, which exist precisely so that cross-system phrases can be drilled as a single unit. The user can see the first region, not the continuation.

## Observed behavior

- Create a segment with two rectangles spanning a line break.
- Open the piece, start a session, begin a drill on that segment.
- Only the first (or "current") rectangle is colored on the PDF. The second is not visible.
- Tapping the region-navigation chevrons moves the focus, but still only one region is drawn at a time.
- In edit mode (back on the piece dashboard), both rectangles are correctly drawn.

## Expected behavior

During practice/drill mode, **all regions of the active segment are drawn simultaneously** on the PDF, so the user can see the whole phrase. Region navigation (the chevrons in the drill UI) continues to control which region the PDF is centered on, but does not hide the other regions.

Other, non-active segments stay hidden in drill mode as they do today.

## Grounding — where the bug lives

- `Piano-Practice-Accompany/Views/FocusedPDFView.swift:99–123` — `refreshHighlight()`. Line 112–119 builds a hardcoded single-element `SegmentHighlightPage.Overlay` array from `segment.bounds[currentRegionIndex]`. This is the bug.
- `Piano-Practice-Accompany/Views/PDFReaderView.swift:162–177` — `syncPageOverlays()` in **edit mode** correctly loops `for bounds in segment.bounds`. Use this as the reference pattern.
- `Piano-Practice-Accompany/Models/Segment.swift:36` — `bounds: [SegmentBounds]` is the array of regions.
- `Piano-Practice-Accompany/Views/SegmentHighlightPage.swift:32–43` — the custom-draw path iterates `for overlay in overlays`, so as soon as the overlay list contains all regions, they all render. No PDFKit-level changes needed.
- `Piano-Practice-Accompany/Views/DrillScreen.swift:185–218` — region-navigation chevron logic. This should continue to drive the *scroll/center* target but should no longer control which regions are *drawn*.

## PM decisions

1. **Visual emphasis between regions.** Options:
   - **a) All regions equal.** Same color, same opacity. The user's eye follows the phrase naturally.
   - **b) Current region emphasized; others dimmed.** Current at full opacity, others at ~40% opacity.

   **Recommendation: (a), all equal.** The purpose of multi-region is that the phrase is one thing; we shouldn't visually split it. Region navigation is about scroll target, not visual hierarchy. Engineer: if you have reason to prefer (b), flag it — otherwise ship (a).

2. **Scroll / center behavior.** Unchanged: when the user taps the "next region" chevron, the PDF scrolls so that region is centered. No auto-zoom (per existing policy, see CLAUDE.md "Bug patterns to watch — auto-zoom").

## Acceptance criteria

1. In practice/drill mode, a segment with N regions draws all N rectangles on the PDF from the moment the drill begins.
2. Tapping region-navigation chevrons scrolls between regions without hiding or toggling the other rectangles.
3. Edit mode is unchanged — still draws all regions, still supports editing each.
4. Single-region segments render identically to before (no regression).
5. Visual styling of the active segment in practice mode matches today's (color, opacity); the change is that it now appears on every region of the segment, not just the first.

## Out of scope

- Changes to how regions are authored (segmentation gestures).
- Changes to the region-navigation UX (chevron placement, keyboard shortcut, etc.).
- Cross-segment multi-region (merged segments already handle this).
- Auto-zoom to fit the full phrase.
