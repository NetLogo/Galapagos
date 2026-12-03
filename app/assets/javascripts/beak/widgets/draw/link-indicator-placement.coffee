INDICATOR_SAMPLES = 32

headingToward = (dx, dy) ->
  (Math.atan2(dx, dy) * 180 / Math.PI + 360) % 360

isPlainLine = (line) ->
  dashes = line['dash-pattern']
  line['is-visible'] and line['x-offset'] is 0 and dashes.length is 2 and dashes[0] is 1 and dashes[1] is 0

isTooSimpleToPaint = ({ curviness, lines }) ->
  not lines[0]['is-visible'] and not lines[2]['is-visible'] and curviness is 0 and isPlainLine(lines[1])

simpleIndicatorPlacement = (x1, y1, x2, y2, destSize) ->
  length = Math.hypot(x2 - x1, y2 - y1)
  back   = destSize * 2 / 3
  xcomp  = (x1 - x2) / length * back
  ycomp  = (y1 - y2) / length * back
  xmid   = (x1 - x2) / 2
  ymid   = (y1 - y2) / 2
  if Math.abs(xmid) < Math.abs(xcomp) and Math.abs(ymid) < Math.abs(ycomp)
    xcomp = xmid
    ycomp = ymid
  { x: x2 + xcomp, y: y2 + ycomp, heading: headingToward(x2 - x1, y2 - y1) }

curvedIndicatorPlacement = (x1, y1, x2, y2, controlX, controlY, destSize, onePixel) ->
  pointAt = (t) ->
    u = 1 - t
    [u * u * x2 + 2 * u * t * controlX + t * t * x1, u * u * y2 + 2 * u * t * controlY + t * t * y1]

  radius    = (destSize + 1) / 2
  isOutside = (t) ->
    [px, py] = pointAt(t)
    Math.hypot(px - x2, py - y2) > radius

  outsideIndex = [1..INDICATOR_SAMPLES].find((i) -> isOutside(i / INDICATOR_SAMPLES))
  if not outsideIndex?
    return null

  lo = (outsideIndex - 1) / INDICATOR_SAMPLES
  hi = outsideIndex / INDICATOR_SAMPLES
  loop
    [lx, ly] = pointAt(lo)
    [hx, hy] = pointAt(hi)
    break if Math.hypot(hx - lx, hy - ly) <= onePixel / 4
    mid = (lo + hi) / 2
    if isOutside(mid) then hi = mid else lo = mid

  [x, y] = pointAt(hi)
  u      = 1 - hi
  dx     = 2 * u * (controlX - x2) + 2 * hi * (x1 - controlX)
  dy     = 2 * u * (controlY - y2) + 2 * hi * (y1 - controlY)
  { x, y, heading: headingToward(-dx, -dy) }

directionIndicatorPlacement = (x1, y1, x2, y2, controlX, controlY, destSize, isSimple, onePixel) ->
  if isSimple
    simpleIndicatorPlacement(x1, y1, x2, y2, destSize)
  else
    curvedIndicatorPlacement(x1, y1, x2, y2, controlX, controlY, destSize, onePixel)

export {
  directionIndicatorPlacement,
  isTooSimpleToPaint
}
