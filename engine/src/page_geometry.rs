//! Glyph boxes on a page as geometry, whatever language made the page: the box nearest a point
//! (a click), and a selection's shape over the lines it covers. Typst's pages (hit, selection)
//! and LaTeX's (crate::latex) both stand on it.

/// A box on a page, in points from its top left.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Rect {
    pub left: f64,
    pub right: f64,
    pub top: f64,
    pub bottom: f64,
}

/// A rectangle on a page, in points from its top left.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Area {
    pub page: usize,
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
}

/// How far a coordinate is outside [low, high]; 0 inside.
pub fn outside(value: f64, low: f64, high: f64) -> f64 {
    (low - value).max(value - high).max(0.0)
}

/// The box nearest (x, y): on the nearest line first, then nearest along it; and whether the
/// point is on the box itself. None without boxes.
pub fn nearest(boxes: &[Rect], x: f64, y: f64) -> Option<(usize, bool)> {
    let distance = |b: &Rect| (outside(y, b.top, b.bottom), outside(x, b.left, b.right));
    let (index, found) = boxes.iter().enumerate().min_by(|(_, a), (_, b)| {
        distance(a)
            .partial_cmp(&distance(b))
            .unwrap_or(std::cmp::Ordering::Equal)
    })?;
    Some((index, distance(found) == (0.0, 0.0)))
}

/// A line of selected boxes: their extent.
#[derive(Debug, Clone, Copy)]
pub struct Line {
    pub left: f64,
    pub right: f64,
    pub top: f64,
    pub bottom: f64,
}

/// The boxes grouped into lines, top to bottom: a box whose middle is within a line's height
/// belongs to it.
pub fn lines(mut boxes: Vec<Rect>) -> Vec<Line> {
    let middle = |b: &Rect| (b.top + b.bottom) / 2.0;
    boxes.sort_by(|a, b| middle(a).total_cmp(&middle(b)));
    let mut lines: Vec<Line> = Vec::new();
    for b in &boxes {
        match lines.last_mut() {
            Some(line) if middle(b) <= line.bottom => {
                line.left = line.left.min(b.left);
                line.right = line.right.max(b.right);
                line.top = line.top.min(b.top);
                line.bottom = line.bottom.max(b.bottom);
            }
            _ => lines.push(Line {
                left: b.left,
                right: b.right,
                top: b.top,
                bottom: b.bottom,
            }),
        }
    }
    lines
}

/// The left and right edges of the text a selection covers on a page.
#[derive(Debug, Clone, Copy)]
pub struct Column {
    pub left: f64,
    pub right: f64,
}

/// The extent of all the page's text between the selection's first and last line, so that a
/// selection starting on a short line still reaches the text's right edge. None without lines.
pub fn column(all: &[Rect], lines: &[Line]) -> Option<Column> {
    let (first, last) = (lines.first()?, lines.last()?);
    let within = |b: &&Rect| (first.top..=last.bottom).contains(&((b.top + b.bottom) / 2.0));
    let inside: Vec<&Rect> = all.iter().filter(within).collect();
    Some(Column {
        left: inside.iter().map(|b| b.left).fold(f64::INFINITY, f64::min),
        right: inside
            .iter()
            .map(|b| b.right)
            .fold(f64::NEG_INFINITY, f64::max),
    })
}

/// A page's areas: the first line from the selection's start (or the left edge, when it began on
/// an earlier page) to the right edge, the full width down to the last line, and the last line
/// from the left edge to the selection's end (or the right edge, when it goes on).
pub fn shape(
    page: usize,
    lines: &[Line],
    column: Column,
    from_before: bool,
    goes_on: bool,
) -> Vec<Area> {
    let (Some(first), Some(last)) = (lines.first(), lines.last()) else {
        return Vec::new();
    };
    let (left, right) = (column.left, column.right);
    let start = if from_before { left } else { first.left };
    let end = if goes_on { right } else { last.right };
    let area = |x0: f64, x1: f64, y0: f64, y1: f64| Area {
        page,
        x: x0,
        y: y0,
        width: x1 - x0,
        height: y1 - y0,
    };
    if lines.len() == 1 {
        return vec![area(start, end, first.top, first.bottom)];
    }
    // Lines set close together may overlap: they then meet halfway.
    let (first_bottom, last_top) = if first.bottom > last.top {
        let middle = (first.bottom + last.top) / 2.0;
        (middle, middle)
    } else {
        (first.bottom, last.top)
    };
    let mut areas = vec![area(start, right, first.top, first_bottom)];
    if last_top > first_bottom {
        areas.push(area(left, right, first_bottom, last_top));
    }
    areas.push(area(left, end, last_top, last.bottom));
    areas
}

#[cfg(test)]
mod tests {
    use super::*;

    fn rect(left: f64, top: f64) -> Rect {
        Rect {
            left,
            right: left + 5.0,
            top,
            bottom: top + 10.0,
        }
    }

    #[test]
    fn the_nearest_box_is_on_the_nearest_line() {
        let boxes = [rect(0.0, 0.0), rect(100.0, 0.0), rect(0.0, 20.0)];
        assert_eq!(nearest(&boxes, 2.0, 5.0), Some((0, true)));
        assert_eq!(
            nearest(&boxes, 90.0, 4.0),
            Some((1, false)),
            "beside a line: along it"
        );
        assert_eq!(nearest(&boxes, 50.0, 26.0), Some((2, false)));
        assert_eq!(nearest(&[], 0.0, 0.0), None);
    }

    #[test]
    fn a_selection_over_three_lines_is_three_areas() {
        let selected = vec![rect(30.0, 0.0), rect(0.0, 12.0), rect(0.0, 24.0)];
        let all = [
            rect(0.0, 0.0),
            rect(30.0, 0.0),
            rect(60.0, 12.0),
            rect(0.0, 24.0),
        ];
        let lines = lines(selected);
        assert_eq!(lines.len(), 3);
        let areas = shape(0, &lines, column(&all, &lines).unwrap(), false, false);
        assert_eq!(areas.len(), 3);
        assert_eq!(
            (areas[0].x, areas[0].width),
            (30.0, 35.0),
            "from the start to the right edge"
        );
        assert_eq!(
            (areas[2].x, areas[2].width),
            (0.0, 5.0),
            "to the end on the last line"
        );
    }
}
