require_relative 'xrandr_parser'

class MonitorRepository
  def initialize(parser: XrandrParser.new)
    @parser = parser
  end

  def all = @parser.call(`xrandr --query`)
  def connected = all.select(&:connected)

  def apply(configurations)
    cmd = build_command(configurations)
    puts "Executing: #{cmd}"
    system(cmd)
  end

  private

  def build_command(configurations)
    "xrandr " + configurations.map do |cfg|
      parts = ["--output #{cfg[:name]}"]
      parts << "--mode #{cfg[:resolution]}" if cfg[:resolution]
      parts << "--rate #{cfg[:refresh]}" if cfg[:refresh]
      parts << "--pos #{cfg[:x]}x#{cfg[:y]}"
      parts << "--primary" if cfg[:primary]
      parts.join(' ')
    end.join(' ')
  end
end
