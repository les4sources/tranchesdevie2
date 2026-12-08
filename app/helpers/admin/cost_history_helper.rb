# frozen_string_literal: true

# Petite courbe en escalier de l'historique d'un coûtant : chaque palier tient
# jusqu'au suivant, la dernière marche va jusqu'à aujourd'hui.
module Admin::CostHistoryHelper
  def cost_history_chart(prices, width: 520, height: 120)
    points = prices.sort_by { |p| [ p.active_from, p.id ] }.map { |p| [ p.active_from, p.amount_cents ] }
    return if points.size < 2

    first_day = points.first[0]
    last_day = [ Date.current, points.last[0] ].max
    span = [ (last_day - first_day).to_i, 1 ].max
    min, max = points.map(&:last).minmax
    pad = [ (max - min) * 0.15, 5 ].max
    low, high = min - pad, max + pad
    left, right, top, bottom = 48, 8, 8, 22

    x = ->(day) { left + (day - first_day).to_f / span * (width - left - right) }
    y = ->(cents) { top + (high - cents).to_f / (high - low) * (height - top - bottom) }

    path = points.each_with_index.map do |(day, cents), index|
      next_day = points[index + 1]&.first || last_day
      "#{x.(day).round(1)},#{y.(cents).round(1)} #{x.(next_day).round(1)},#{y.(cents).round(1)}"
    end.join(" ")

    euros = ->(cents) { number_to_currency(cents / 100.0, unit: "€", separator: ",", delimiter: " ", format: "%n %u") }

    tag.svg(width: "100%", viewBox: "0 0 #{width} #{height}", role: "img", "aria-label": "Évolution du coûtant", class: "block") do
      safe_join([
        tag.line(x1: left, x2: width - right, y1: y.(max), y2: y.(max), stroke: "var(--border-subtle)", "stroke-dasharray": "3 3"),
        tag.line(x1: left, x2: width - right, y1: y.(min), y2: y.(min), stroke: "var(--border-subtle)", "stroke-dasharray": "3 3"),
        tag.text(euros.(max), x: left - 6, y: y.(max) + 4, "text-anchor": "end", "font-size": 10, fill: "var(--text-muted)"),
        tag.text(euros.(min), x: left - 6, y: y.(min) + 4, "text-anchor": "end", "font-size": 10, fill: "var(--text-muted)"),
        tag.polyline(points: path, fill: "none", stroke: "var(--brand)", "stroke-width": 2, "stroke-linejoin": "round"),
        *points.map { |day, cents| tag.circle(cx: x.(day).round(1), cy: y.(cents).round(1), r: 3, fill: "var(--brand)") },
        tag.text(l(first_day, format: :short), x: left, y: height - 6, "font-size": 10, fill: "var(--text-muted)"),
        tag.text(l(last_day, format: :short), x: width - right, y: height - 6, "text-anchor": "end", "font-size": 10, fill: "var(--text-muted)")
      ])
    end
  end
end
