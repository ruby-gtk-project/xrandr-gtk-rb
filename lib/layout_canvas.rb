# frozen_string_literal: true

require_relative 'monitor_rect'
require_relative 'edge_snapper'

class LayoutCanvas
  attr_reader :widget, :rects

  CANVAS_PADDING = 40

  def initialize(monitors:, on_change:, on_primary_change:)
    @on_change = on_change
    @on_primary_change = on_primary_change
    @rects = build_rects(monitors)
    @snapper = EdgeSnapper.new(@rects)
    @dragging = nil
    @snap_guides = { vertical: [], horizontal: [] }
    @current_scale = 1
    @current_offset_x = 0
    @current_offset_y = 0
    @widget = build
  end

  def configurations
    @rects.map(&:to_config)
  end

  def update_rect(name:, width:, height:)
    rect = @rects.find { |r| r.name == name }
    return unless rect

    rect.width = width
    rect.height = height
    @drawing_area.queue_draw
  end

  def set_primary(name)
    @rects.each { |r| r.primary = (r.name == name) }
    @drawing_area.queue_draw
  end

  def primary_name
    @rects.find(&:primary)&.name
  end

  private

  def build_rects(monitors)
    monitors.map do |m|
      MonitorRect.new(
        name: m.name,
        x: m.position&.x || 0,
        y: m.position&.y || 0,
        width: m.width || m.dimensions[0],
        height: m.height || m.dimensions[1],
        primary: m.primary?
      )
    end
  end

  def build
    frame = Gtk::Frame.new
    frame.label = "Layout (drag to reposition, right-click for primary)"
    frame.vexpand = true

    @drawing_area = Gtk::DrawingArea.new
    @drawing_area.set_size_request(400, 250)
    @drawing_area.set_draw_func do |area, cr, width, height|
      draw(area, cr, width, height)
    end

    drag = Gtk::GestureDrag.new
    drag.signal_connect('drag-begin') { |_, x, y| on_drag_begin(x, y) }
    drag.signal_connect('drag-update') { |_, dx, dy| on_drag_update(dx, dy) }
    drag.signal_connect('drag-end') { |_, dx, dy| on_drag_end(dx, dy) }
    @drawing_area.add_controller(drag)

    click = Gtk::GestureClick.new
    click.button = 3
    click.signal_connect('pressed') { |_, _, x, y| on_right_click(x, y) }
    @drawing_area.add_controller(click)

    frame.child = @drawing_area
    frame
  end

  def draw(_area, cr, width, height)
    cr.set_source_rgb(0.15, 0.15, 0.15)
    cr.paint

    scale, offset_x, offset_y = calculate_transform(width, height)
    @current_scale = scale
    @current_offset_x = offset_x
    @current_offset_y = offset_y

    draw_snap_guides(cr, scale, offset_x, offset_y)
    @rects.each { |rect| draw_monitor(cr, rect, scale, offset_x, offset_y) }
  end

  def draw_snap_guides(cr, scale, offset_x, offset_y)
    cr.set_source_rgba(0.2, 0.8, 0.2, 0.8)
    cr.set_line_width(2)
    cr.set_dash([5, 5])

    @snap_guides[:vertical].each do |x_pos|
      sx = (x_pos * scale) + offset_x
      cr.move_to(sx, 0)
      cr.line_to(sx, @drawing_area.height)
      cr.stroke
    end

    @snap_guides[:horizontal].each do |y_pos|
      sy = (y_pos * scale) + offset_y
      cr.move_to(0, sy)
      cr.line_to(@drawing_area.width, sy)
      cr.stroke
    end

    cr.set_dash([])
  end

  def calculate_transform(canvas_width, canvas_height)
    return [1, 0, 0] if @rects.empty?

    min_x = @rects.map(&:x).min
    min_y = @rects.map(&:y).min
    max_x = @rects.map(&:right).max
    max_y = @rects.map(&:bottom).max

    total_width = [max_x - min_x, 1].max
    total_height = [max_y - min_y, 1].max

    scale_x = (canvas_width - CANVAS_PADDING * 2).to_f / total_width
    scale_y = (canvas_height - CANVAS_PADDING * 2).to_f / total_height
    scale = [scale_x, scale_y, 0.15].min

    offset_x = CANVAS_PADDING - (min_x * scale) + ((canvas_width - CANVAS_PADDING * 2 - total_width * scale) / 2)
    offset_y = CANVAS_PADDING - (min_y * scale) + ((canvas_height - CANVAS_PADDING * 2 - total_height * scale) / 2)

    [scale, offset_x, offset_y]
  end

  def draw_monitor(cr, rect, scale, offset_x, offset_y)
    x = (rect.x * scale) + offset_x
    y = (rect.y * scale) + offset_y
    w = rect.width * scale
    h = rect.height * scale

    is_dragging = rect == @dragging

    h_color, s, l = rect.color
    l = l + 0.1 if is_dragging
    r, g, b = hsl_to_rgb(h_color, s, l)

    cr.set_source_rgb(r, g, b)
    cr.rectangle(x, y, w, h)
    cr.fill

    cr.set_source_rgb(1, 1, 1)
    cr.rectangle(x, y, w, h)
    cr.set_line_width(rect.primary ? 3 : 1)
    cr.stroke

    cr.set_source_rgb(1, 1, 1)
    cr.select_font_face("Sans", Cairo::FontSlant::NORMAL, Cairo::FontWeight::BOLD)
    cr.set_font_size(14)

    text = rect.name
    extents = cr.text_extents(text)
    tx = x + (w - extents.width) / 2
    ty = y + (h + extents.height) / 2

    cr.move_to(tx, ty)
    cr.show_text(text)

    cr.set_font_size(10)
    pos_text = "#{rect.width}x#{rect.height}+#{rect.x}+#{rect.y}"
    extents = cr.text_extents(pos_text)
    cr.move_to(x + (w - extents.width) / 2, ty + 16)
    cr.show_text(pos_text)

    if rect.primary
      cr.set_font_size(9)
      cr.move_to(x + 4, y + 12)
      cr.show_text("PRIMARY")
    end
  end

  def hsl_to_rgb(h, s, l)
    c = (1 - (2 * l - 1).abs) * s
    x = c * (1 - ((h * 6) % 2 - 1).abs)
    m = l - c / 2

    r, g, b = case (h * 6).floor
              when 0 then [c, x, 0]
              when 1 then [x, c, 0]
              when 2 then [0, c, x]
              when 3 then [0, x, c]
              when 4 then [x, 0, c]
              else [c, 0, x]
              end

    [r + m, g + m, b + m]
  end

  def on_drag_begin(x, y)
    @rects.reverse_each do |rect|
      if rect.contains?(x, y, scale: @current_scale, offset_x: @current_offset_x, offset_y: @current_offset_y)
        @dragging = rect
        @drag_start_x = rect.x
        @drag_start_y = rect.y
        break
      end
    end
  end

  def on_drag_update(dx, dy)
    return unless @dragging

    @dragging.x = @drag_start_x + (dx / @current_scale).round
    @dragging.y = @drag_start_y + (dy / @current_scale).round

    @snap_guides = @snapper.find_snap_guides(@dragging)
    @snapper.snap(@dragging)

    @drawing_area.queue_draw
  end

  def on_drag_end(_dx, _dy)
    return unless @dragging

    @snapper.snap(@dragging)
    normalize_positions
    @snap_guides = { vertical: [], horizontal: [] }
    @dragging = nil
    @drawing_area.queue_draw
    @on_change.call
  end

  def normalize_positions
    min_x = @rects.map(&:x).min
    min_y = @rects.map(&:y).min

    @rects.each do |rect|
      rect.x -= min_x
      rect.y -= min_y
    end
  end

  def on_right_click(x, y)
    @rects.each do |rect|
      if rect.contains?(x, y, scale: @current_scale, offset_x: @current_offset_x, offset_y: @current_offset_y)
        @rects.each { |r| r.primary = false }
        rect.primary = true
        @drawing_area.queue_draw
        @on_change.call
        @on_primary_change.call(rect.name)
        break
      end
    end
  end
end
