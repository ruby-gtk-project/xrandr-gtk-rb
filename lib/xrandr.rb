require 'gtk4'

require_relative 'monitor_repository'
require_relative 'layout_canvas'
require_relative 'monitor_card'

class Xrandr
  def build
    app.tap do
      app.signal_connect('activate') do
        app.add_window(window)
        refresh
        window.present
      end
    end
  end

  def refresh
    @monitors = nil
    @canvas = nil
    @cards = nil
    @scrolled_window = nil
    @main_box = nil
    @primary_row = nil
    @primary_label = nil
    @primary_combo = nil
    @settings_label = nil
    @info_label = nil
    @button_row = nil
    @refresh_button = nil
    @apply_button = nil

    window.tap do |win|
      win.title = 'Monitor Manager'
      win.set_default_size(700, 600)
      win.child = scrolled_window
    end

    scrolled_window.tap do |sw|
      sw.hscrollbar_policy = :never
      sw.vscrollbar_policy = :automatic
      sw.child = main_box
    end

    main_box.tap do |box|
      box.orientation = :vertical
      box.spacing = 12
      box.margin_top = 16
      box.margin_bottom = 16
      box.margin_start = 16
      box.margin_end = 16

      box.append(canvas.build)
      box.append(Gtk::Separator.new(:horizontal))
      box.append(primary_row)
      box.append(settings_label)

      cards.each { |card| box.append(card.build) }

      box.append(Gtk::Separator.new(:horizontal))
      box.append(info_label)
      box.append(button_row)
    end

    primary_row.tap do |row|
      row.spacing = 12
      row.margin_top = 8

      row.append(primary_label)
      row.append(primary_combo)

      primary_label.tap do |l|
        l.label = "Primary Display:"
        l.xalign = 0
      end

      primary_combo.tap do |c|
        c.model = Gtk::StringList.new(monitor_names)
        c.selected = monitor_names.index(current_primary_name) || 0
        c.signal_connect('notify::selected') do
          name = monitor_names[c.selected]
          canvas.set_primary(name)
          update_info
        end
      end
    end

    settings_label.tap do |l|
      l.markup = "<b>Display Settings</b>"
      l.xalign = 0
      l.margin_top = 8
    end

    info_label.tap do |l|
      l.xalign = 0
      l.wrap = true
      l.selectable = true
    end

    button_row.tap do |row|
      row.margin_top = 12
      row.halign = :end

      row.append(refresh_button)
      row.append(apply_button)

      refresh_button.tap do |btn|
        btn.label = 'Refresh'
        btn.signal_connect('clicked') { refresh }
      end

      apply_button.tap do |btn|
        btn.label = 'Apply'
        btn.add_css_class('suggested-action')
        btn.signal_connect('clicked') { apply_configuration }
      end
    end

    update_info
  end

  def app = @app ||= Gtk::Application.new('com.example.monitors', :default_flags)
  def window = @window ||= Gtk::ApplicationWindow.new(app)
  def scrolled_window = @scrolled_window ||= Gtk::ScrolledWindow.new
  def main_box = @main_box ||= Gtk::Box.new(:vertical, 0)
  def primary_row = @primary_row ||= Gtk::Box.new(:horizontal, 0)
  def primary_label = @primary_label ||= Gtk::Label.new
  def primary_combo = @primary_combo ||= Gtk::DropDown.new
  def settings_label = @settings_label ||= Gtk::Label.new
  def info_label = @info_label ||= Gtk::Label.new
  def button_row = @button_row ||= Gtk::Box.new(:horizontal, 8)
  def refresh_button = @refresh_button ||= Gtk::Button.new
  def apply_button = @apply_button ||= Gtk::Button.new

  def repository = @repository ||= MonitorRepository.new

  def monitors
    @monitors ||= repository.connected
  end

  def monitor_names = monitors.map(&:name)

  def current_primary_name
    monitors.find(&:primary?)&.name || monitor_names.first
  end

  def canvas
    @canvas ||= LayoutCanvas.new(
      monitors: monitors,
      on_change: -> { update_info },
      on_primary_change: ->(name) { sync_primary_dropdown(name) }
    )
  end

  def cards
    @cards ||= monitors.map do |monitor|
      MonitorCard.new(
        monitor: monitor,
        canvas: canvas,
        on_change: -> { update_info }
      )
    end
  end

  def load_monitors
    @monitors = nil
    @canvas = nil
    @cards = nil
  end

  def sync_primary_dropdown(name)
    idx = monitor_names.index(name)
    primary_combo.selected = idx if idx
  end

  def update_info
    cmd = build_command(build_configurations)
    info_label.markup = "<b>Command:</b>\n<tt>#{cmd}</tt>"
  end

  def build_configurations
    canvas_configs = canvas.configurations

    cards.map do |card|
      canvas_cfg = canvas_configs.find { |c| c[:name] == card.instance_variable_get(:@monitor).name }
      {
        name: card.instance_variable_get(:@monitor).name,
        resolution: card.selected_resolution,
        refresh: card.selected_refresh,
        x: canvas_cfg[:x],
        y: canvas_cfg[:y],
        primary: canvas_cfg[:primary]
      }
    end
  end

  def build_command(configurations)
    "xrandr " + configurations.map do |cfg|
      parts = ["--output #{cfg[:name]}"]
      parts << "--mode #{cfg[:resolution]}"
      parts << "--rate #{cfg[:refresh]}"
      parts << "--pos #{cfg[:x]}x#{cfg[:y]}"
      parts << "--primary" if cfg[:primary]
      parts.join(' ')
    end.join(' ')
  end

  def apply_configuration
    repository.apply(build_configurations)
  end
end
