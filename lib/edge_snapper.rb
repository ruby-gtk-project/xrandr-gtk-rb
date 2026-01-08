class EdgeSnapper
  SNAP_THRESHOLD = 50

  def initialize(rects)
    @rects = rects
  end

  def snap(rect)
    snap_x = find_horizontal_snap(rect)
    snap_y = find_vertical_snap(rect)

    rect.x = snap_x if snap_x
    rect.y = snap_y if snap_y

    { x: snap_x, y: snap_y }
  end

  def find_snap_guides(rect)
    { vertical: [], horizontal: [] }.tap do |guides|
      other_rects(rect).each do |other|
        guides[:vertical].concat(vertical_snap_guides(rect, other))
        guides[:horizontal].concat(horizontal_snap_guides(rect, other))
      end
    end
  end

  private

  def other_rects(rect) = @rects.reject { |r| r == rect }

  def find_horizontal_snap(rect)
    candidates = []

    other_rects(rect).each do |other|
      next unless vertical_overlap?(rect, other)

      try_snap(candidates, rect.x, other.right)
      try_snap(candidates, rect.right, other.x) { |pos| pos - rect.width }
      try_snap(candidates, rect.x, other.x)
      try_snap(candidates, rect.right, other.right) { |pos| pos - rect.width }
    end

    try_snap(candidates, rect.x, 0)
    candidates.min_by { |c| c[:diff] }&.dig(:pos)
  end

  def find_vertical_snap(rect)
    candidates = []

    other_rects(rect).each do |other|
      next unless horizontal_overlap?(rect, other)

      try_snap(candidates, rect.y, other.bottom)
      try_snap(candidates, rect.bottom, other.y) { |pos| pos - rect.height }
      try_snap(candidates, rect.y, other.y)
      try_snap(candidates, rect.bottom, other.bottom) { |pos| pos - rect.height }
    end

    try_snap(candidates, rect.y, 0)
    candidates.min_by { |c| c[:diff] }&.dig(:pos)
  end

  def try_snap(candidates, from, to)
    diff = (from - to).abs
    return unless diff < SNAP_THRESHOLD

    pos = block_given? ? yield(to) : to
    candidates << { pos: pos, diff: diff }
  end

  def vertical_overlap?(a, b)
    a.bottom + SNAP_THRESHOLD > b.y && a.y - SNAP_THRESHOLD < b.bottom
  end

  def horizontal_overlap?(a, b)
    a.right + SNAP_THRESHOLD > b.x && a.x - SNAP_THRESHOLD < b.right
  end

  def vertical_snap_guides(rect, other)
    [].tap do |guides|
      guides << other.right if (rect.x - other.right).abs < SNAP_THRESHOLD
      guides << other.x if (rect.right - other.x).abs < SNAP_THRESHOLD
      guides << other.x if (rect.x - other.x).abs < SNAP_THRESHOLD
      guides << other.right if (rect.right - other.right).abs < SNAP_THRESHOLD
    end.uniq
  end

  def horizontal_snap_guides(rect, other)
    [].tap do |guides|
      guides << other.bottom if (rect.y - other.bottom).abs < SNAP_THRESHOLD
      guides << other.y if (rect.bottom - other.y).abs < SNAP_THRESHOLD
      guides << other.y if (rect.y - other.y).abs < SNAP_THRESHOLD
      guides << other.bottom if (rect.bottom - other.bottom).abs < SNAP_THRESHOLD
    end.uniq
  end
end
