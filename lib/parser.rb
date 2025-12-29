# frozen_string_literal: true

require_relative 'models'

class XrandrParser
  MONITOR_PATTERN = /^(\S+)\s+(connected|disconnected)(?:\s+primary)?(?:\s+(\d+)x(\d+)\+(\d+)\+(\d+))?/
  MODE_PATTERN = /^\s+(\d+x\d+)\s+(.*)/

  def call(output)
    chunks = []
    current_chunk = []

    output.lines.each do |line|
      if line.match?(MONITOR_PATTERN)
        chunks << current_chunk unless current_chunk.empty?
        current_chunk = [line]
      else
        current_chunk << line
      end
    end
    chunks << current_chunk unless current_chunk.empty?

    chunks.filter_map { |chunk| parse_monitor(chunk) }
  end

  private

  def parse_monitor(lines)
    header = lines.first
    match = header&.match(MONITOR_PATTERN)
    match && build_monitor(match, lines.drop(1), header.include?('primary'))
  end

  def build_monitor(match, mode_lines, is_primary)
    modes = parse_modes(mode_lines, is_primary)
    DisplayInfo.new(
      name: match[1],
      connected: match[2] == 'connected',
      modes: modes,
      current_mode: modes.find(&:current),
      width: match[3]&.to_i,
      height: match[4]&.to_i,
      position: match[3] ? PositionInfo.new(x: match[5].to_i, y: match[6].to_i) : nil
    )
  end

  def parse_modes(lines, is_primary)
    lines
      .lazy
      .filter_map { |line| line.match(MODE_PATTERN) }
      .map { |m| build_mode(m, is_primary) }
      .to_a
  end

  def build_mode(match, is_primary)
    rate_str = match[2]
    rates = rate_str.scan(/([\d.]+)(\*)?(\+)?/).map do |(rate, active, _preferred)|
      { rate: rate.to_f.round(2), active: !active.nil? }
    end

    ModeInfo.new(
      resolution: match[1],
      refresh_rates: rates,
      current: rate_str.include?('*'),
      primary: is_primary && rate_str.include?('*')
    )
  end
end
