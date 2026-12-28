# Guided questions, compared

<!-- Written by Tools/Identification/guided/report.py. Don't edit by hand. -->

Synthetic sessions with a simulated diver: they compare methods, and don't show how real divers will fare.
[What each policy is](CC-007B.md#ablation). Check suites give totals only.

### known, 76 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 13 | 19 | 25 | 27 | 0.283 | – | – | 0 | – | – | – |
| CC-007A | 23 | 34 | 47 | 57 | 0.430 | 43 / 6 | 33 of 49 | 0 | 4.59 | 1.95 / 0.82 | 66 |
| coverage | 22 | 33 | 42 | 52 | 0.415 | 36 / 6 | 27 of 49 | 0 | 4.61 | 1.96 / 0.70 | 71 |
| utility | 23 | 35 | 47 | 59 | 0.439 | 44 / 5 | 34 of 49 | 0 | 4.58 | 2.01 / 0.75 | 64 |
| incomplete | 23 | 39 | 44 | 56 | 0.440 | 42 / 5 | 32 of 49 | 0 | 4.64 | 1.80 / 0.65 | 75 |
| contradictions | 25 | 39 | 50 | 58 | 0.462 | 42 / 5 | 31 of 49 | 0 | 4.61 | 2.01 / 0.75 | 66 |
| **CC-007B** | 24 | 41 | 49 | 63 | 0.469 | 47 / 4 | 36 of 49 | 0 | 4.61 | 1.92 / 0.51 | 58 |

### development, 131 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 33 | 55 | 66 | 81 | 0.382 | – | – | 3 | – | – | – |
| CC-007A | 43 | 70 | 82 | 97 | 0.463 | 46 / 26 | 21 of 50 | 8 | 4.01 | 1.44 / 0.79 | 67 |
| coverage | 44 | 75 | 83 | 98 | 0.478 | 53 / 23 | 23 of 50 | 6 | 3.99 | 1.48 / 0.79 | 61 |
| utility | 48 | 69 | 82 | 95 | 0.481 | 46 / 23 | 19 of 50 | 7 | 3.86 | 1.47 / 0.80 | 58 |
| incomplete | 46 | 77 | 89 | 99 | 0.498 | 52 / 17 | 24 of 50 | 7 | 3.89 | 1.37 / 0.64 | 60 |
| contradictions | 44 | 72 | 83 | 97 | 0.471 | 47 / 24 | 21 of 50 | 8 | 3.98 | 1.42 / 0.78 | 66 |
| **CC-007B** | 56 | 86 | 92 | 103 | 0.559 | 58 / 12 | 26 of 50 | 5 | 3.88 | 1.31 / 0.66 | 55 |

### catalogue-development, 150 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 0 | 1 | 1 | 2 | 0.021 | – | – | 1 | – | – | – |
| CC-007A | 8 | 21 | 23 | 29 | 0.117 | 28 / 1 | 27 of 148 | 1 | 4.77 | 2.34 / 0.64 | 242 |
| coverage | 6 | 19 | 20 | 26 | 0.099 | 25 / 1 | 24 of 148 | 1 | 4.81 | 2.29 / 0.69 | 240 |
| utility | 7 | 19 | 23 | 33 | 0.111 | 32 / 1 | 31 of 148 | 1 | 4.75 | 2.36 / 0.63 | 238 |
| incomplete | 13 | 19 | 26 | 32 | 0.134 | 32 / 0 | 30 of 148 | 1 | 4.75 | 2.12 / 0.55 | 264 |
| contradictions | 7 | 21 | 23 | 33 | 0.115 | 32 / 1 | 31 of 148 | 1 | 4.83 | 2.41 / 0.63 | 232 |
| **CC-007B** | 9 | 17 | 21 | 29 | 0.111 | 29 / 0 | 27 of 148 | 1 | 4.67 | 2.11 / 0.61 | 242 |

### catalogue-development-hidden, 150 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 0 | 1 | 1 | 1 | 0.014 | – | – | 1 | – | – | – |
| CC-007A | 5 | 11 | 11 | 16 | 0.064 | 15 / 1 | 15 of 149 | 1 | 4.79 | 1.81 / 0.93 | 241 |
| coverage | 5 | 12 | 12 | 17 | 0.067 | 16 / 1 | 16 of 149 | 1 | 4.80 | 1.98 / 0.71 | 238 |
| utility | 3 | 9 | 9 | 14 | 0.051 | 14 / 1 | 14 of 149 | 1 | 4.77 | 1.87 / 0.93 | 234 |
| incomplete | 5 | 12 | 15 | 16 | 0.069 | 15 / 1 | 15 of 149 | 1 | 4.75 | 1.78 / 0.86 | 262 |
| contradictions | 5 | 11 | 11 | 14 | 0.061 | 14 / 1 | 14 of 149 | 1 | 4.83 | 1.90 / 0.94 | 232 |
| **CC-007B** | 2 | 12 | 13 | 19 | 0.059 | 18 / 0 | 18 of 149 | 1 | 4.69 | 1.95 / 0.63 | 235 |

### check, 118 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 29 | 52 | 58 | 69 | 0.378 | – | – | 3 | – | – | – |
| CC-007A | 38 | 54 | 67 | 82 | 0.437 | 41 / 23 | 22 of 49 | 8 | 3.97 | 1.55 / 0.89 | 43 |
| **CC-007B** | 40 | 60 | 69 | 81 | 0.456 | 36 / 20 | 17 of 49 | 4 | 3.85 | 1.37 / 0.66 | 38 |

### catalogue-check, 150 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 1 | 2 | 2 | 5 | 0.020 | – | – | 1 | – | – | – |
| CC-007A | 12 | 21 | 29 | 38 | 0.149 | 36 / 2 | 34 of 145 | 1 | 4.83 | 2.37 / 0.61 | 250 |
| **CC-007B** | 11 | 23 | 33 | 43 | 0.152 | 41 / 1 | 38 of 145 | 1 | 4.77 | 2.32 / 0.57 | 246 |

### catalogue-check-hidden, 150 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 1 | 1 | 2 | 5 | 0.017 | – | – | 1 | – | – | – |
| CC-007A | 6 | 10 | 17 | 23 | 0.081 | 21 / 3 | 20 of 145 | 1 | 4.80 | 1.90 / 0.87 | 250 |
| **CC-007B** | 5 | 14 | 20 | 27 | 0.084 | 26 / 0 | 22 of 145 | 1 | 4.77 | 2.15 / 0.61 | 238 |

### catalogue-check-2, 150 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 1 | 2 | 4 | 5 | 0.023 | – | – | 5 | – | – | – |
| CC-007A | 6 | 18 | 22 | 32 | 0.107 | 28 / 1 | 27 of 145 | 5 | 4.69 | 2.35 / 0.53 | 235 |
| **CC-007B** | 7 | 16 | 27 | 37 | 0.114 | 32 / 2 | 32 of 145 | 5 | 4.50 | 2.23 / 0.54 | 221 |

### catalogue-check-2-hidden, 150 sessions with a known species

| | First | First 3 | First 5 | First 10 | Reciprocal rank | Higher / lower | Brought into ten | Wrong, shown good or strong | Questions | Helped / hurt | Not sure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Description only | 1 | 1 | 2 | 4 | 0.017 | – | – | 5 | – | – | – |
| CC-007A | 4 | 9 | 11 | 18 | 0.059 | 16 / 1 | 15 of 146 | 5 | 4.69 | 1.95 / 0.91 | 228 |
| **CC-007B** | 3 | 9 | 16 | 22 | 0.067 | 20 / 1 | 19 of 146 | 5 | 4.50 | 2.10 / 0.55 | 221 |

### When the right species was first reached

Sessions in which it stood first, in three or in ten after so many questions, for the first time. 0 is the description alone.

| Suite | Policy | Reached | 0 | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---:|---:|---:|---:|---:|---:|
| known | CC-007A | First | 13 | 3 | 8 | 3 | 2 | 2 |
| known | CC-007A | First 3 | 19 | 8 | 10 | 4 | 4 | 1 |
| known | CC-007A | First 10 | 27 | 11 | 12 | 4 | 6 | 1 |
| known | CC-007B | First | 13 | 3 | 8 | 2 | 2 | 1 |
| known | CC-007B | First 3 | 19 | 11 | 8 | 1 | 2 | 5 |
| known | CC-007B | First 10 | 27 | 14 | 8 | 4 | 5 | 6 |
| development | CC-007A | First | 33 | 8 | 9 | 6 | 6 | 0 |
| development | CC-007A | First 3 | 55 | 18 | 8 | 4 | 4 | 0 |
| development | CC-007A | First 10 | 81 | 12 | 6 | 6 | 2 | 0 |
| development | CC-007B | First | 33 | 10 | 8 | 4 | 5 | 5 |
| development | CC-007B | First 3 | 55 | 18 | 8 | 6 | 5 | 2 |
| development | CC-007B | First 10 | 81 | 14 | 7 | 7 | 1 | 0 |
| catalogue-development | CC-007A | First | 0 | 1 | 2 | 0 | 3 | 5 |
| catalogue-development | CC-007A | First 3 | 1 | 4 | 2 | 4 | 7 | 5 |
| catalogue-development | CC-007A | First 10 | 2 | 8 | 3 | 6 | 11 | 5 |
| catalogue-development | CC-007B | First | 0 | 2 | 3 | 2 | 3 | 1 |
| catalogue-development | CC-007B | First 3 | 1 | 5 | 5 | 4 | 2 | 2 |
| catalogue-development | CC-007B | First 10 | 2 | 9 | 6 | 3 | 9 | 3 |
| catalogue-development-hidden | CC-007A | First | 0 | 1 | 0 | 1 | 2 | 2 |
| catalogue-development-hidden | CC-007A | First 3 | 1 | 2 | 2 | 1 | 6 | 2 |
| catalogue-development-hidden | CC-007A | First 10 | 1 | 3 | 3 | 2 | 6 | 4 |
| catalogue-development-hidden | CC-007B | First | 0 | 1 | 0 | 0 | 0 | 2 |
| catalogue-development-hidden | CC-007B | First 3 | 1 | 2 | 3 | 4 | 2 | 3 |
| catalogue-development-hidden | CC-007B | First 10 | 1 | 6 | 6 | 2 | 3 | 7 |
| check | CC-007A | First | 29 | 8 | 4 | 7 | 2 | 4 |
| check | CC-007A | First 3 | 52 | 8 | 7 | 5 | 3 | 2 |
| check | CC-007A | First 10 | 69 | 8 | 4 | 6 | 1 | 5 |
| check | CC-007B | First | 29 | 7 | 8 | 6 | 3 | 2 |
| check | CC-007B | First 3 | 52 | 7 | 10 | 5 | 1 | 2 |
| check | CC-007B | First 10 | 69 | 8 | 3 | 5 | 1 | 2 |
| catalogue-check | CC-007A | First | 1 | 1 | 2 | 1 | 7 | 2 |
| catalogue-check | CC-007A | First 3 | 2 | 1 | 6 | 3 | 11 | 2 |
| catalogue-check | CC-007A | First 10 | 5 | 7 | 10 | 5 | 11 | 7 |
| catalogue-check | CC-007B | First | 1 | 2 | 3 | 0 | 6 | 2 |
| catalogue-check | CC-007B | First 3 | 2 | 2 | 7 | 6 | 8 | 2 |
| catalogue-check | CC-007B | First 10 | 5 | 8 | 11 | 9 | 6 | 8 |
| catalogue-check-hidden | CC-007A | First | 1 | 0 | 1 | 2 | 5 | 0 |
| catalogue-check-hidden | CC-007A | First 3 | 1 | 1 | 5 | 3 | 4 | 1 |
| catalogue-check-hidden | CC-007A | First 10 | 5 | 4 | 11 | 2 | 7 | 2 |
| catalogue-check-hidden | CC-007B | First | 1 | 1 | 2 | 1 | 2 | 1 |
| catalogue-check-hidden | CC-007B | First 3 | 1 | 3 | 7 | 3 | 4 | 0 |
| catalogue-check-hidden | CC-007B | First 10 | 5 | 6 | 7 | 4 | 5 | 4 |
| catalogue-check-2 | CC-007A | First | 1 | 0 | 3 | 2 | 1 | 1 |
| catalogue-check-2 | CC-007A | First 3 | 2 | 4 | 2 | 2 | 8 | 3 |
| catalogue-check-2 | CC-007A | First 10 | 5 | 5 | 7 | 6 | 8 | 5 |
| catalogue-check-2 | CC-007B | First | 1 | 0 | 1 | 2 | 4 | 1 |
| catalogue-check-2 | CC-007B | First 3 | 2 | 2 | 4 | 3 | 2 | 3 |
| catalogue-check-2 | CC-007B | First 10 | 5 | 6 | 11 | 8 | 5 | 6 |
| catalogue-check-2-hidden | CC-007A | First | 1 | 0 | 2 | 2 | 1 | 1 |
| catalogue-check-2-hidden | CC-007A | First 3 | 1 | 3 | 0 | 2 | 2 | 3 |
| catalogue-check-2-hidden | CC-007A | First 10 | 4 | 3 | 4 | 3 | 3 | 5 |
| catalogue-check-2-hidden | CC-007B | First | 1 | 0 | 0 | 0 | 3 | 0 |
| catalogue-check-2-hidden | CC-007B | First 3 | 1 | 1 | 2 | 0 | 2 | 4 |
| catalogue-check-2-hidden | CC-007B | First 10 | 4 | 3 | 6 | 3 | 4 | 5 |
