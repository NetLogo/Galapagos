import assert from 'assert'
import { directionIndicatorPlacement } from '../main/beak/widgets/draw/link-indicator-placement.js'

onePixel = 1 / 20

assertClose = (actual, expected, tolerance, message) ->
  assert.ok(Math.abs(actual - expected) <= tolerance, "#{message}: expected #{expected}, got #{actual}")

distance = (x1, y1, x2, y2) ->
  Math.hypot(x2 - x1, y2 - y1)

describe('directionIndicatorPlacement', () ->

  describe('for a plain straight link', () ->

    it('sits two thirds of the destination size back from the destination', () ->
      { x, y, heading } = directionIndicatorPlacement(0, 0, 10, 0, 5, 0, 1, true, onePixel)
      assertClose(x, 10 - 2 / 3, 1e-9, 'x')
      assertClose(y, 0, 1e-9, 'y')
      assertClose(heading, 90, 1e-9, 'heading')
    )

    it('is clamped to the midpoint when the link is too short', () ->
      { x, y } = directionIndicatorPlacement(0, 0, 1, 1, 0.5, 0.5, 3, true, onePixel)
      assertClose(x, 0.5, 1e-9, 'x')
      assertClose(y, 0.5, 1e-9, 'y')
    )

    it('points toward the destination in each direction', () ->
      cases = [
        [[0, 0, 0, 10], 0]
        [[0, 0, 10, 0], 90]
        [[0, 0, 0, -10], 180]
        [[0, 0, -10, 0], 270]
      ]
      for [[x1, y1, x2, y2], expected] in cases
        { heading } = directionIndicatorPlacement(x1, y1, x2, y2, (x1 + x2) / 2, (y1 + y2) / 2, 1, true, onePixel)
        assertClose(heading, expected, 1e-9, "heading toward (#{x2}, #{y2})")
    )

  )

  describe('for a shaped link', () ->

    it('sits where a straight link leaves the destination circle', () ->
      { x, y, heading } = directionIndicatorPlacement(0, 0, 10, 0, 5, 0, 2, false, onePixel)
      assertClose(distance(x, y, 10, 0), 1.5, onePixel / 4, 'distance from destination')
      assertClose(y, 0, 1e-9, 'y')
      assertClose(heading, 90, 1e-9, 'heading')
    )

    it('sits on a curved link and follows its tangent', () ->
      [x1, y1, x2, y2, cx, cy] = [0, 0, 10, 0, 5, 4]
      { x, y, heading } = directionIndicatorPlacement(x1, y1, x2, y2, cx, cy, 1, false, onePixel)
      assertClose(distance(x, y, x2, y2), 1, onePixel / 4, 'distance from destination')

      t = [0...1000].map((i) -> i / 1000).reduce((best, t) ->
        u  = 1 - t
        px = u * u * x2 + 2 * u * t * cx + t * t * x1
        py = u * u * y2 + 2 * u * t * cy + t * t * y1
        d  = distance(x, y, px, py)
        if d < best.d then { d, t } else best
      , { d: Infinity, t: 0 })
      assert.ok(t.d < onePixel, "distance from curve was #{t.d}")

      assert.ok(heading > 90 and heading < 180, "heading #{heading} should point down and to the right")
    )

    it('is not drawn when the link ends inside the destination circle', () ->
      placement = directionIndicatorPlacement(0, 0, 0.5, 0, 0.25, 0, 2, false, onePixel)
      assert.equal(placement, null)
    )

  )

)
