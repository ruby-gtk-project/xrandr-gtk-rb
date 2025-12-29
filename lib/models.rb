# frozen_string_literal: true

DisplayInfo = Data.define(:name, :connected, :modes, :current_mode, :position, :width, :height) do
  def primary? = current_mode&.primary
  def current_resolution = current_mode&.resolution
  def current_refresh = current_mode&.current_refresh
  def available_resolutions = modes.map(&:resolution).uniq
  def dimensions = current_resolution&.split('x')&.map(&:to_i) || [1920, 1080]
end

ModeInfo = Data.define(:resolution, :refresh_rates, :current, :primary) do
  def current_refresh = current ? refresh_rates.find { |r| r[:active] }&.dig(:rate) : refresh_rates.first&.dig(:rate)
  def to_s = "#{resolution} @ #{current_refresh}Hz"
end

PositionInfo = Data.define(:x, :y)
