//! Uniform grid for finding things close to each other.

use glam::Vec2;

/// Items are stored ordered by cell, so neighbors share cache lines and every row of
/// cells is one contiguous slice.
pub struct Grid<T> {
    pub cell: f32,
    pub columns: usize,
    pub rows: usize,
    starts: Vec<u32>,
    next: Vec<u32>,
    cells: Vec<u32>,
    items: Vec<T>,
}

impl<T: Copy> Grid<T> {
    pub fn new() -> Self {
        Self {
            cell: 1.0,
            columns: 1,
            rows: 1,
            starts: vec![0, 0],
            next: Vec::new(),
            cells: Vec::new(),
            items: Vec::new(),
        }
    }

    /// Rebuild for `size` meters of map, from unsorted items and their positions.
    pub fn rebuild(&mut self, cell: f32, size: Vec2, source: &[T], position: impl Fn(&T) -> Vec2) {
        self.cell = cell;
        self.columns = (size.x / cell) as usize + 1;
        self.rows = (size.y / cell) as usize + 1;
        self.starts.clear();
        self.starts.resize(self.columns * self.rows + 1, 0);
        self.cells.clear();
        for item in source {
            let p = position(item);
            let index = self.row(p.y) * self.columns + self.column(p.x);
            self.cells.push(index as u32);
            self.starts[index + 1] += 1;
        }
        for i in 1..self.starts.len() {
            self.starts[i] += self.starts[i - 1];
        }
        self.items.clear();
        self.items.extend_from_slice(source);
        self.next.clone_from(&self.starts);
        for (item, &index) in source.iter().zip(&self.cells) {
            let slot = &mut self.next[index as usize];
            self.items[*slot as usize] = *item;
            *slot += 1;
        }
    }

    pub fn column(&self, x: f32) -> usize {
        ((x / self.cell).max(0.0) as usize).min(self.columns - 1)
    }

    pub fn row(&self, y: f32) -> usize {
        ((y / self.cell).max(0.0) as usize).min(self.rows - 1)
    }

    /// Items in cells `first..=last` of a row.
    pub fn span(&self, row: usize, first: usize, last: usize) -> &[T] {
        let start = self.starts[row * self.columns + first] as usize;
        let end = self.starts[row * self.columns + last + 1] as usize;
        &self.items[start..end]
    }

    /// All items in the cells that a rectangle touches.
    pub fn around(&self, min: Vec2, max: Vec2) -> impl Iterator<Item = &T> {
        let (first, last) = (self.column(min.x), self.column(max.x));
        (self.row(min.y)..=self.row(max.y)).flat_map(move |row| self.span(row, first, last))
    }
}
