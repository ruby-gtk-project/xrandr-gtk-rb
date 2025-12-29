# frozen_string_literal: true

class MonitorRect
  attr_accessor :name, :x, :y, :width, :height, :primary, :color

  def initialize(name:, x:, y:, width:, height:, primary: false)
    @name = name
    @x = x
    @y = y
    @width = width
    @height = height
    @primary = primary
    @color = generate_color(name)
  end

  def right = x + width
  def bottom = y + height

  def edges
    { left: x, right: right, top: y, bottom: bottom }
  end

  def contains?(px, py, scale:, offset_x:, offset_y:)
    sx = (x * scale) + offset_x
    sy = (y * scale) + offset_y
    sw = width * scale
    sh = height * scale

    px >= sx && px <= sx + sw && py >= sy && py <= sy + sh
  end

  def to_config
    { name: name, x: x, y: y, width: width, height: height, primary: primary }
  end

  private

  def generate_color(name)
    hash = name.bytes.reduce(0) { |acc, b| acc + b }
    hue = (hash * 137) % 360
    [hue / 360.0, 0.6, 0.7]
  end
end
