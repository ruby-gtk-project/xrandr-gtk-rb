# frozen_string_literal: true

class MonitorCard
  attr_reader :widget, :monitor

  def initialize(monitor:, canvas:, on_change:)
    @monitor = monitor
    @canvas = canvas
    @on_change = on_change
    @widget = build
  end

  def selected_resolution
    @resolutions[@resolution_combo.selected]
  end

  def selected_refresh
    rates = refresh_rates_for(@resolutions[@resolution_combo.selected])
    rates[@refresh_combo.selected]
  end

  private

  def build
    frame = Gtk::Frame.new
    frame.label = monitor.name
    frame.margin_bottom = 8

    grid = Gtk::Grid.new
    grid.row_spacing = 8
    grid.column_spacing = 12
    grid.margin_top = 8
    grid.margin_bottom = 8
    grid.margin_start = 8
    grid.margin_end = 8

    grid.attach(Gtk::Label.new("Resolution:").tap { |l| l.xalign = 0 }, 0, 0, 1, 1)
    grid.attach(resolution_combo, 1, 0, 1, 1)

    grid.attach(Gtk::Label.new("Refresh:").tap { |l| l.xalign = 0 }, 0, 1, 1, 1)
    grid.attach(refresh_combo, 1, 1, 1, 1)

    frame.child = grid
    frame
  end

  def resolution_combo
    @resolutions = monitor.available_resolutions
    model = Gtk::StringList.new(@resolutions)
    @resolution_combo = Gtk::DropDown.new(model, nil)
    @resolution_combo.hexpand = true

    current_idx = @resolutions.index(monitor.current_resolution) || 0
    @resolution_combo.selected = current_idx

    @resolution_combo.signal_connect('notify::selected') do
      update_refresh_rates
      update_canvas_dimensions
      @on_change.call
    end

    @resolution_combo
  end

  def refresh_combo
    @current_refresh_rates = refresh_rates_for(@resolutions&.first || monitor.current_resolution)
    model = Gtk::StringList.new(@current_refresh_rates.map { |r| "#{r} Hz" })
    @refresh_combo = Gtk::DropDown.new(model, nil)
    @refresh_combo.hexpand = true
    @refresh_combo.selected = current_refresh_index

    @refresh_combo.signal_connect('notify::selected') { @on_change.call }

    @refresh_combo
  end

  def refresh_rates_for(resolution)
    mode = monitor.modes.find { |m| m.resolution == resolution }
    mode&.refresh_rates&.map { |r| r[:rate] } || [60.0]
  end

  def current_refresh_index
    selected_res = @resolutions[@resolution_combo&.selected || 0]
    mode = monitor.modes.find { |m| m.resolution == selected_res }
    mode&.refresh_rates&.index { |r| r[:active] } || 0
  end

  def update_refresh_rates
    @current_refresh_rates = refresh_rates_for(@resolutions[@resolution_combo.selected])
    model = Gtk::StringList.new(@current_refresh_rates.map { |r| "#{r} Hz" })
    @refresh_combo.model = model
    @refresh_combo.selected = 0
  end

  def update_canvas_dimensions
    res = selected_resolution
    w, h = res.split('x').map(&:to_i)
    @canvas.update_rect(name: monitor.name, width: w, height: h)
  end
end
