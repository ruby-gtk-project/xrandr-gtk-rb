# frozen_string_literal: true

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
    guides = { vertical: [], horizontal: [] }

    other_rects.call(rect).each do |other|
      guides[:vertical].concat(vertical_snap_guides(rect, other))
      guides[:horizontal].concat(horizontal_snap_guides(rect, other))
    end

    guides
  end

  private

  def other_rects = ->(rect) { @rects.reject { |r| r == rect } }

  def find_horizontal_snap(rect)
    candidates = []

    other_rects.call(rect).each do |other|
      next unless vertical_overlap?(rect, other)

      diff = (rect.x - other.right).abs
      candidates << { pos: other.right, diff: diff } if diff < SNAP_THRESHOLD

      diff = (rect.right - other.x).abs
      candidates << { pos: other.x - rect.width, diff: diff } if diff < SNAP_THRESHOLD

      diff = (rect.x - other.x).abs
      candidates << { pos: other.x, diff: diff } if diff < SNAP_THRESHOLD

      diff = (rect.right - other.right).abs
      candidates << { pos: other.right - rect.width, diff: diff } if diff < SNAP_THRESHOLD
    end

    candidates << { pos: 0, diff: rect.x.abs } if rect.x.abs < SNAP_THRESHOLD

    candidates.min_by { |c| c[:diff] }&.dig(:pos)
  end

  def find_vertical_snap(rect)
    candidates = []

    other_rects.call(rect).each do |other|
      next unless horizontal_overlap?(rect, other)

      diff = (rect.y - other.bottom).abs
      candidates << { pos: other.bottom, diff: diff } if diff < SNAP_THRESHOLD

      diff = (rect.bottom - other.y).abs
      candidates << { pos: other.y - rect.height, diff: diff } if diff < SNAP_THRESHOLD

      diff = (rect.y - other.y).abs
      candidates << { pos: other.y, diff: diff } if diff < SNAP_THRESHOLD

      diff = (rect.bottom - other.bottom).abs
      candidates << { pos: other.bottom - rect.height, diff: diff } if diff < SNAP_THRESHOLD
    end

    candidates << { pos: 0, diff: rect.y.abs } if rect.y.abs < SNAP_THRESHOLD

    candidates.min_by { |c| c[:diff] }&.dig(:pos)
  end

  def vertical_overlap?(a, b)
    overlap_threshold = SNAP_THRESHOLD
    a.bottom + overlap_threshold > b.y && a.y - overlap_threshold < b.bottom
  end

  def horizontal_overlap?(a, b)
    overlap_threshold = SNAP_THRESHOLD
    a.right + overlap_threshold > b.x && a.x - overlap_threshold < b.right
  end

  def vertical_snap_guides(rect, other)
    guides = []
    threshold = SNAP_THRESHOLD

    guides << other.right if (rect.x - other.right).abs < threshold
    guides << other.x if (rect.right - other.x).abs < threshold
    guides << other.x if (rect.x - other.x).abs < threshold
    guides << other.right if (rect.right - other.right).abs < threshold

    guides.uniq
  end

  def horizontal_snap_guides(rect, other)
    guides = []
    threshold = SNAP_THRESHOLD

    guides << other.bottom if (rect.y - other.bottom).abs < threshold
    guides << other.y if (rect.bottom - other.y).abs < threshold
    guides << other.y if (rect.y - other.y).abs < threshold
    guides << other.bottom if (rect.bottom - other.bottom).abs < threshold

    guides.uniq
  end
end
