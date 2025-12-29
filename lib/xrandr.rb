# frozen_string_literal: true

require 'gtk4'

require_relative 'repository'
require_relative 'layout_canvas'
require_relative 'monitor_card'

class MonitorManagerApp
  def initialize
    @repository = MonitorRepository.new
    @app = Gtk::Application.new('com.example.monitors', :default_flags)
    @app.signal_connect('activate') { |app| activate(app) }
  end

  def run = @app.run

  private

  def activate(app)
    @window = Gtk::ApplicationWindow.new(app)
    @window.title = 'Monitor Manager'
    @window.set_default_size(700, 600)

    @window.child = build_content
    @window.present
  end

  def build_content
    scroll = Gtk::ScrolledWindow.new
    scroll.hscrollbar_policy = :never
    scroll.vscrollbar_policy = :automatic

    box = Gtk::Box.new(:vertical, 12)
    box.margin_top = 16
    box.margin_bottom = 16
    box.margin_start = 16
    box.margin_end = 16

    @monitors = @repository.connected

    @canvas = LayoutCanvas.new(
      monitors: @monitors,
      on_change: -> { update_info },
      on_primary_change: ->(name) { sync_primary_dropdown(name) }
    )
    box.append(@canvas.widget)

    box.append(Gtk::Separator.new(:horizontal))

    box.append(primary_row)

    settings_label = Gtk::Label.new
    settings_label.markup = "<b>Display Settings</b>"
    settings_label.xalign = 0
    settings_label.margin_top = 8
    box.append(settings_label)

    @cards = @monitors.map do |monitor|
      card = MonitorCard.new(monitor: monitor, canvas: @canvas, on_change: -> { update_info })
      box.append(card.widget)
      card
    end

    box.append(Gtk::Separator.new(:horizontal))

    @info_label = Gtk::Label.new
    @info_label.xalign = 0
    @info_label.wrap = true
    @info_label.selectable = true
    update_info

    box.append(@info_label)
    box.append(button_row)

    scroll.child = box
    scroll
  end

  def primary_row
    row = Gtk::Box.new(:horizontal, 12)
    row.margin_top = 8

    label = Gtk::Label.new("Primary Display:")
    label.xalign = 0

    @monitor_names = @monitors.map(&:name)
    model = Gtk::StringList.new(@monitor_names)
    @primary_combo = Gtk::DropDown.new(model, nil)

    current_primary = @monitors.find(&:primary?)&.name || @monitor_names.first
    @primary_combo.selected = @monitor_names.index(current_primary) || 0

    @primary_combo.signal_connect('notify::selected') do
      name = @monitor_names[@primary_combo.selected]
      @canvas.set_primary(name)
      update_info
    end

    row.append(label)
    row.append(@primary_combo)
    row
  end

  def sync_primary_dropdown(name)
    idx = @monitor_names.index(name)
    @primary_combo.selected = idx if idx
  end

  def update_info
    configs = build_configurations
    cmd = build_command(configs)

    @info_label.markup = "<b>Command:</b>\n<tt>#{cmd}</tt>"
  end

  def build_configurations
    canvas_configs = @canvas.configurations

    @cards.map do |card|
      canvas_cfg = canvas_configs.find { |c| c[:name] == card.monitor.name }
      {
        name: card.monitor.name,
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

  def button_row
    row = Gtk::Box.new(:horizontal, 8)
    row.margin_top = 12
    row.halign = :end

    refresh_btn = Gtk::Button.new(label: 'Refresh')
    refresh_btn.signal_connect('clicked') { refresh }

    apply_btn = Gtk::Button.new(label: 'Apply')
    apply_btn.add_css_class('suggested-action')
    apply_btn.signal_connect('clicked') { apply_configuration }

    row.append(refresh_btn)
    row.append(apply_btn)
    row
  end

  def refresh
    @window.child = build_content
  end

  def apply_configuration
    @repository.apply(build_configurations)
    refresh
  end
end
