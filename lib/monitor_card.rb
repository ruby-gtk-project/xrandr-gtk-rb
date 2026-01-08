class MonitorCard
  def initialize(monitor:, canvas:, on_change:)
    @monitor = monitor
    @canvas = canvas
    @on_change = on_change
    @resolutions = monitor.available_resolutions
  end

  def build
    @build ||= Gtk::Frame.new.tap do |frame|
      frame.label = @monitor.name
      frame.margin_bottom = 8
      frame.child = grid

      grid.tap do |g|
        g.row_spacing = 8
        g.column_spacing = 12
        g.margin_top = 8
        g.margin_bottom = 8
        g.margin_start = 8
        g.margin_end = 8

        g.attach(resolution_label, 0, 0, 1, 1)
        g.attach(resolution_combo, 1, 0, 1, 1)
        g.attach(refresh_label, 0, 1, 1, 1)
        g.attach(refresh_combo, 1, 1, 1, 1)
      end

      resolution_label.tap do |l|
        l.label = "Resolution:"
        l.xalign = 0
      end

      resolution_combo.tap do |c|
        c.model = Gtk::StringList.new(@resolutions)
        c.hexpand = true
        c.selected = @resolutions.index(@monitor.current_resolution) || 0
        c.signal_connect('notify::selected') do
          update_refresh_rates
          update_canvas_dimensions
          @on_change.call
        end
      end

      refresh_label.tap do |l|
        l.label = "Refresh:"
        l.xalign = 0
      end

      refresh_combo.tap do |c|
        c.model = Gtk::StringList.new(current_refresh_rates.map { |r| "#{r} Hz" })
        c.hexpand = true
        c.selected = current_refresh_index
        c.signal_connect('notify::selected') { @on_change.call }
      end
    end
  end

  def grid = @grid ||= Gtk::Grid.new
  def resolution_label = @resolution_label ||= Gtk::Label.new
  def resolution_combo = @resolution_combo ||= Gtk::DropDown.new
  def refresh_label = @refresh_label ||= Gtk::Label.new
  def refresh_combo = @refresh_combo ||= Gtk::DropDown.new

  def selected_resolution = @resolutions[resolution_combo.selected]

  def selected_refresh
    rates = refresh_rates_for(selected_resolution)
    rates[refresh_combo.selected]
  end

  private

  def refresh_rates_for(resolution)
    mode = @monitor.modes.find { |m| m.resolution == resolution }
    mode&.refresh_rates&.map { |r| r[:rate] } || [60.0]
  end

  def current_refresh_rates
    @current_refresh_rates ||= refresh_rates_for(@resolutions.first || @monitor.current_resolution)
  end

  def current_refresh_index
    selected_res = @resolutions[resolution_combo.selected] rescue @resolutions.first
    mode = @monitor.modes.find { |m| m.resolution == selected_res }
    mode&.refresh_rates&.index { |r| r[:active] } || 0
  end

  def update_refresh_rates
    @current_refresh_rates = refresh_rates_for(selected_resolution)
    refresh_combo.model = Gtk::StringList.new(@current_refresh_rates.map { |r| "#{r} Hz" })
    refresh_combo.selected = 0
  end

  def update_canvas_dimensions
    w, h = selected_resolution.split('x').map(&:to_i)
    @canvas.update_rect(name: @monitor.name, width: w, height: h)
  end
end
