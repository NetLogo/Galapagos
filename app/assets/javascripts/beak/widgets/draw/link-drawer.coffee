import { netlogoColorToCSS } from "/colors.js"
import { drawShape, drawLabel } from "./draw-shape.js"
import { directionIndicatorPlacement, isTooSimpleToPaint } from "./link-indicator-placement.js"

class Line
  constructor: (@x1, @y1, @x2, @y2) ->

  midpoint: ->
    midpointX = (@x1 + @x2) / 2
    midpointY = (@y1 + @y2) / 2
    [midpointX, midpointY]

traceCurvedLine = (x1, y1, x2, y2, cx, cy, ctx) =>
  ctx.moveTo(x1, y1)
  ctx.quadraticCurveTo(cx, cy, x2, y2)

shouldWrapInDim = (canWrap, dimensionSize, cor1, cor2) ->
  distance = Math.abs(cor1 - cor2)
  canWrap and distance > dimensionSize / 2

calculateComps = (x1, y1, x2, y2, size) ->
  # Comps are NetLogo magic. Taken from the source.
  # JTT 5/1/15
  xcomp = (y2 - y1) / size
  ycomp = (x1 - x2) / size
  [xcomp, ycomp]

calculateSublineOffset = (onePixel, centerOffset, thickness, xcomp, ycomp) ->
  thicknessFactor = thickness / onePixel
  # The `-1` factor is to match NetLogo desktop behavior
  xOff = -1 * centerOffset * thicknessFactor * xcomp
  yOff = -1 * centerOffset * thicknessFactor * ycomp
  [xOff, yOff]

getOffsetSubline = (x1, y1, x2, y2, xOff, yOff) ->
  lx1 = x1 + xOff
  lx2 = x2 + xOff
  ly1 = y1 + yOff
  ly2 = y2 + yOff
  new Line(lx1, ly1, lx2, ly2)

calculateControlPoint = (midpointX, midpointY, curviness, xcomp, ycomp) ->
  controlX  = midpointX - curviness * xcomp
  controlY  = midpointY - curviness * ycomp
  [controlX, controlY]

drawSubline = ({x1, y1, x2, y2}, dashPattern, thickness, color, isCurved, controlX, controlY, ctx, onePixel) ->
  ctx.save()
  ctx.beginPath()

  ctx.setLineDash(dashPattern.map((x) => x * onePixel))
  ctx.strokeStyle = netlogoColorToCSS(color)
  ctx.lineWidth   = thickness

  ctx.lineCap = if isCurved then 'round' else 'square'

  traceCurvedLine(x1, y1, x2, y2, controlX, controlY, ctx)

  ctx.stroke()

  ctx.setLineDash([1, 0])
  ctx.restore()

drawLinkShape = ({ x, y, heading }, color, thickness, linkShape, shape, ctx, onePixel) ->
  ctx.save()

  ctx.translate(x, y)

  if linkShape['direction-indicator'].rotate
    ctx.rotate((180 - heading) / 360 * 2 * Math.PI)
  else
    ctx.rotate(Math.PI)

  patchSize    = 1 / onePixel
  numLines     = linkShape.lines.filter((line) -> line['is-visible']).length
  scale        = (thickness * Math.sqrt(patchSize / 2) + 2) * Math.max(1, numLines / 1.5)
  strokePixels = Math.max(1, thickness * patchSize)

  ctx.scale(scale, scale)

  drawShape(ctx, onePixel, color, shape, strokePixels / scale)

  ctx.restore()

drawLinkLabel = (worldShape, x, y, labelText, color, ctx, fontSize, font) ->
  drawLabel(worldShape, ctx, x - 3 * worldShape.onePixel, y + 3 * worldShape.onePixel, labelText, color, fontSize, font)

drawLink = (shapelist, link, end1, end2, worldShape, ctx, fontSize, font, isStamp = false) ->
  if not link['hidden?']
    { color, thickness } = link
    { xcor: x1, ycor: y1 } = end1
    { xcor: x2, ycor: y2 } = end2
    destSize = end2.size ? 1
    { onePixel, wrapX, wrapY, worldWidth, worldHeight } = worldShape

    adjustedThickness = if thickness > onePixel then thickness else onePixel # LOL?

    wrapX = shouldWrapInDim(wrapX, worldWidth,  x1, x2)
    wrapY = shouldWrapInDim(wrapY, worldHeight, y1, y2)

    getWrappedLines(x1, y1, x2, y2, worldShape, wrapX, wrapY)
    .forEach(drawLinkLine(shapelist, worldShape, link, adjustedThickness, destSize, ctx, isStamp, fontSize, font))

drawLinkLine = (
  shapelist,
  worldShape,
  { color, size, thickness: linkThickness, 'directed?': isDirected, shape: shapeName, label
  , 'label-color': labelColor },
  thickness,
  destSize,
  ctx,
  isStamp,
  fontSize,
  font
) => ({ x1, y1, x2, y2 }) =>

  shape = shapelist[shapeName]
  { curviness, lines } = shape

  # Draw the middle line last so the arrow shape will always be on top
  [0, 2, 1].forEach(
    (i) =>

      { 'x-offset': centerOffset, 'dash-pattern': dashPattern, 'is-visible': isVisible } = lines[i]

      isMiddleLine = i is 1

      [xcomp, ycomp] = calculateComps(x1, y1, x2, y2, size)
      [xOff,  yOff]  = calculateSublineOffset(worldShape.onePixel, centerOffset, thickness, xcomp, ycomp)
      offsetSubline  = getOffsetSubline(x1, y1, x2, y2, xOff, yOff)

      [midpointX, midpointY] = offsetSubline.midpoint()
      [controlX,  controlY]  = calculateControlPoint(midpointX, midpointY, curviness, xcomp, ycomp)

      if isVisible
        isCurved = curviness > 0
        drawSubline(
          offsetSubline,
          dashPattern,
          thickness,
          color,
          isCurved,
          controlX,
          controlY,
          ctx,
          worldShape.onePixel
        )

      if isMiddleLine
        if isDirected and size > (.25 * worldShape.onePixel)
          dirIndicator = shape['direction-indicator']
          oneP         = worldShape.onePixel
          isSimple     = isTooSimpleToPaint(shape)
          placement    = directionIndicatorPlacement(x1, y1, x2, y2, controlX, controlY, destSize, isSimple, oneP)
          if placement?
            drawLinkShape(placement, color, linkThickness, shape, dirIndicator, ctx, oneP)

        hasLabel = label?
        if hasLabel and not isStamp
          drawLinkLabel(worldShape, controlX, controlY, label, labelColor, ctx, fontSize, font)

  )

getWrappedLines = (x1, y1, x2, y2, worldShape, lineWrapsX, lineWrapsY) ->
  { worldWidth, worldHeight } = worldShape

  if lineWrapsX and lineWrapsY
    if x1 < x2
      if y1 < y2
        [
          new Line(x1, y1, x2 - worldWidth, y2 - worldHeight),
          new Line(x1 + worldWidth, y1, x2, y2 - worldHeight),
          new Line(x1 + worldWidth, y1 + worldHeight, x2, y2),
          new Line(x1, y1 + worldHeight, x2 - worldWidth, y2)
        ]
      else
        [
          new Line(x1, y1, x2 - worldWidth, y2 + worldHeight),
          new Line(x1 + worldWidth, y1, x2, y2 + worldHeight),
          new Line(x1 + worldWidth, y1 - worldHeight, x2, y2),
          new Line(x1, y1 - worldHeight, x2 - worldWidth, y2)
        ]
    else
      if y1 < y2
        [
          new Line(x1, y1, x2 + worldWidth, y2 - worldHeight),
          new Line(x1 - worldWidth, y1, x2, y2 - worldHeight),
          new Line(x1 - worldWidth, y1 + worldHeight, x2, y2),
          new Line(x1, y1 + worldHeight, x2 + worldWidth, y2)
        ]
      else
        [
          new Line(x1, y1, x2 + worldWidth, y2 + worldHeight),
          new Line(x1 - worldWidth, y1, x2, y2 + worldHeight),
          new Line(x1 - worldWidth, y1 - worldHeight, x2, y2),
          new Line(x1, y1 - worldHeight, x2 + worldWidth, y2)
        ]
  else if lineWrapsX
    if x1 < x2
      [
        new Line(x1, y1, x2 - worldWidth, y2),
        new Line(x1 + worldWidth, y1, x2, y2)
      ]
    else
      [
        new Line(x1, y1, x2 + worldWidth, y2),
        new Line(x1 - worldWidth, y1, x2, y2)
      ]
  else if lineWrapsY
    if y1 < y2
      [
        new Line(x1, y1, x2, y2 - worldHeight),
        new Line(x1, y1 + worldHeight, x2, y2)
      ]
    else
      [
        new Line(x1, y1 - worldHeight, x2, y2),
        new Line(x1, y1, x2, y2 + worldHeight)
      ]
  else
    [ new Line(x1, y1, x2, y2) ]

export {
  Line,
  drawLink
}
