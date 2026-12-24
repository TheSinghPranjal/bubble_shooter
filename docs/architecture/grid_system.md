# Grid system

World units: bubble radius `r = 1`. Origin is the top-left of the board, y grows downward.

- 11 columns in flush rows, 10 in shifted rows. Board width `22`, height `32`.
- `x = r + 2r*col + (shifted ? r : 0)`, `y = r + sqrt(3)*r*row`.
- A row is shifted when `(row + parity)` is odd. `parity` belongs to the board, so inserting a row at the
  ceiling moves every bubble straight down and flips `parity`; no bubble changes column.
- 16 stored rows. Settling on row 14 or lower crosses the danger line and ends the run.

Neighbours (never by distance):

| | left/right | upper | lower |
|---|---|---|---|
| flush row | (0,-1) (0,+1) | (-1,-1) (-1,0) | (+1,-1) (+1,0) |
| shifted row | (0,-1) (0,+1) | (-1,0) (-1,+1) | (+1,0) (+1,+1) |

Screen conversion is one uniform scale plus an offset (`BoardViewport`), used for both painting and input.
Hex distance (bomb radius) is breadth-first over the neighbour table.
