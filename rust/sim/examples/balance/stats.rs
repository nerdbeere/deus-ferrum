//! What a number of matches says, and how sure that is.

/// 19 times out of 20, the real value is within this many standard errors.
pub const SURE: f64 = 1.96;

/// A share with its error, by Wilson: also right for few matches and for extreme shares.
pub struct Share {
    pub middle: f64,
    pub low: f64,
    pub high: f64,
}

pub fn share(wins: usize, count: usize) -> Share {
    let n = count.max(1) as f64;
    let p = wins as f64 / n;
    let z2 = SURE * SURE;
    let middle = (p + z2 / (2.0 * n)) / (1.0 + z2 / n);
    let half = SURE * (p * (1.0 - p) / n + z2 / (4.0 * n * n)).sqrt() / (1.0 + z2 / n);
    Share {
        middle: p,
        low: middle - half,
        high: middle + half,
    }
}

impl std::fmt::Display for Share {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        let [middle, low, high] = [self.middle, self.low, self.high].map(|x| x * 100.0);
        write!(f, "{middle:3.0}% ({low:.0} to {high:.0})")
    }
}

pub fn logistic(x: f64) -> f64 {
    1.0 / (1.0 + (-x).exp())
}

/// Explains who wins by the features of a match, all at once: the chance of the west is
/// `logistic(sum of weight * feature)`.
pub struct Model {
    pub weights: Vec<f64>,
    /// Inverse of the information in the data: errors of the weights and how they depend on
    /// each other.
    covariance: Vec<Vec<f64>>,
}

impl Model {
    /// `ridge` holds weights back that the data says little about. It is the inverse of the
    /// variance that one expects for them.
    pub fn fit(rows: &[(Vec<f64>, bool)], ridge: &[f64]) -> Self {
        let n = ridge.len();
        let mut weights = vec![0.0; n];
        let mut covariance = Vec::new();
        for _ in 0..30 {
            let mut gradient: Vec<f64> = (0..n).map(|i| -ridge[i] * weights[i]).collect();
            let mut information = vec![vec![0.0; n]; n];
            for (i, &ridge) in ridge.iter().enumerate() {
                information[i][i] = ridge;
            }
            for (x, won) in rows {
                let p = logistic(dot(&weights, x));
                let used: Vec<usize> = (0..n).filter(|&i| x[i] != 0.0).collect();
                for &i in &used {
                    gradient[i] += x[i] * (*won as u8 as f64 - p);
                    for &j in &used {
                        information[i][j] += x[i] * x[j] * p * (1.0 - p);
                    }
                }
            }
            covariance = inverse(information);
            let steps: Vec<f64> = covariance.iter().map(|row| dot(row, &gradient)).collect();
            weights.iter_mut().zip(&steps).for_each(|(w, s)| *w += s);
            if steps.iter().all(|step| step.abs() < 1e-9) {
                break;
            }
        }
        Self {
            weights,
            covariance,
        }
    }

    /// A sum of weights, and its standard error.
    pub fn combine(&self, factors: &[f64]) -> (f64, f64) {
        let spread: Vec<f64> = self.covariance.iter().map(|r| dot(r, factors)).collect();
        (
            dot(&self.weights, factors),
            dot(&spread, factors).max(0.0).sqrt(),
        )
    }
}

pub fn dot(a: &[f64], b: &[f64]) -> f64 {
    a.iter().zip(b).map(|(a, b)| a * b).sum()
}

fn inverse(mut m: Vec<Vec<f64>>) -> Vec<Vec<f64>> {
    let n = m.len();
    let mut out: Vec<Vec<f64>> = (0..n)
        .map(|i| (0..n).map(|j| (i == j) as u8 as f64).collect())
        .collect();
    for column in 0..n {
        let best = (column..n).max_by(|&a, &b| m[a][column].abs().total_cmp(&m[b][column].abs()));
        let best = best.expect("not empty");
        m.swap(column, best);
        out.swap(column, best);
        let pivot = m[column][column];
        for j in 0..n {
            m[column][j] /= pivot;
            out[column][j] /= pivot;
        }
        for row in (0..n).filter(|&row| row != column) {
            let factor = m[row][column];
            if factor != 0.0 {
                for j in 0..n {
                    m[row][j] -= factor * m[column][j];
                    out[row][j] -= factor * out[column][j];
                }
            }
        }
    }
    out
}

/// Even numbers from 0 to 1 from a counter, the same on every computer.
pub struct Dice(u64);

impl Dice {
    pub fn new(seed: u64) -> Self {
        Self(seed)
    }

    pub fn roll(&mut self) -> f64 {
        // SplitMix64
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        ((z ^ (z >> 31)) >> 11) as f64 / (1u64 << 53) as f64
    }

    pub fn below(&mut self, count: usize) -> usize {
        (self.roll() * count as f64) as usize
    }

    pub fn pick<T: Copy>(&mut self, from: &[T]) -> T {
        from[self.below(from.len())]
    }

    pub fn shuffle<T>(&mut self, list: &mut [T]) {
        for i in (1..list.len()).rev() {
            list.swap(i, self.below(i + 1));
        }
    }
}

pub fn median(values: &mut [f32]) -> f32 {
    values.sort_by(f32::total_cmp);
    values.get(values.len() / 2).copied().unwrap_or(0.0)
}
