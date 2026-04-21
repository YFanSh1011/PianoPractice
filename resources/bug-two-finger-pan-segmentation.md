# Two-Finger Pan in Segmentation Mode — Shipped, Still Not Working

**Type:** Bug (regression of recently shipped feature)
**Reporter:** developer (self-reported — "still not implemented")
**Priority:** medium — segmentation is already the biggest pain point per user feedback; making it worse on fresh documents compounds the issue
**Status:** ready for engineering investigation

## Problem

Commit `b7bbf16` ("Segmentation mode: two-finger pan, one-finger draw") shipped the intended gesture split. In practice, users still can't pan the PDF with two fingers while in segmentation/edit mode — the pan is consumed or lost.

## Observed behavior

- Enter a piece, switch to edit/segmentation mode.
- Attempt to pan the PDF with two fingers. Expected: the PDF scrolls as though in read mode. Actual: nothing happens, or the pan is intermittent.
- One-finger draw (the draw-a-rectangle gesture) works as expected.

The user has reported this experience repeatedly — we have to treat it as broken, not as a misunderstanding of the gesture.

## Expected behavior

- In segmentation mode: one finger draws a new segment rectangle; two fingers pan the PDF (inherited from PDFKit's scroll recognizer).
- In non-segmentation modes (dashboard, practice): one finger pans the PDF as PDFKit defaults.

## Grounding — where the code lives

The implementation matches the pattern documented in CLAUDE.md §7 ("Pan gestures on a container above PDFView are fragile"):

- `Piano-Practice-Accompany/Views/PDFDrawingView.swift:49–54` — `point(inside:with:)` override is present and returns `false` when `event.allTouches?.count > 1`, so multi-touch events are meant to fall through the overlay to the underlying PDFView.
- `Piano-Practice-Accompany/Views/PDFReaderView.swift:138–143` — `applyScrollTouchPolicy()` sets `scroll.panGestureRecognizer.minimumNumberOfTouches = drawingEnabled ? 2 : 1`.
- `PDFReaderView.swift:129, 135` — `applyScrollTouchPolicy()` is called in `load()` and `layoutSubviews()`.

## Likely root cause

The b7bbf16 commit message specifically addresses this: PDFKit recreates its internal scroll view when a document is loaded, which resets the `minimumNumberOfTouches` on the pan recognizer back to 1. The fix in that commit was an **async re-apply** of the touch policy after document load. Check whether that async dispatch is still present and whether it covers all the re-entry points:

1. After `pdfView.document = doc` is assigned.
2. After the delegate installs `classForPage()` and layout completes.
3. After any later re-layout that PDFKit may trigger internally (e.g. rotation, scale change).

**First investigation step:** add a breakpoint or print on `applyScrollTouchPolicy()` and confirm (a) it's being called after document load, and (b) `scroll.panGestureRecognizer.minimumNumberOfTouches` is actually 2 at the moment the user places two fingers down. If the value is 1 at touch-down time, the re-apply isn't firing at the right point. If it's 2 but pan still fails, the overlay is eating the touches — check `isUserInteractionEnabled` and z-order of the overlay.

**Second investigation step:** verify `point(inside:with:)` is firing on the overlay when two fingers touch. If it isn't even being consulted, the overlay may not be the top-most interactive view, or the gesture arbitration is resolving before hit-testing (e.g. a gesture recognizer with a lower failure requirement claims the touches first).

## PM decisions / open questions

None. This is a straightforward bug — fix it.

## Acceptance criteria

1. In segmentation/edit mode, two-finger pan scrolls the PDF reliably on the first attempt after opening a piece (not after a warm-up gesture).
2. Survives document reload (scroll to new page, return, etc.) — two-finger pan stays working.
3. One-finger draw is unaffected — drawing segments still works.
4. In non-segmentation modes, one-finger pan still works (no regression from tightening the policy).
5. Works on the iPad Pro 13" (M4) simulator; test on real hardware if the developer's dog-food iPad is handy.

## Out of scope

- Rethinking the segmentation gesture set (one-finger draw + two-finger pan is correct; we just need it to work).
- Pencil-specific behavior (explicitly cut from v1).
