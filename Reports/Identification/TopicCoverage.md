# What the follow-up questions can read

For each of the 27 questions and each of the 4,798 species, what the app's own code finds. Made by
`Tools/Identification/topic_coverage.py`; don't edit it by hand. Figures for programs: [TopicCoverage.json](TopicCoverage.json).

**Unknown means not recorded, never "no".** Questions about stripes count only species with recorded stripes, and spots likewise.
Nothing here was reviewed by a person.

## Coverage

| Question | Applies to | Records alone | Before this pass | Now | Share | Unknown | Doesn't apply | Sources disagree |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Which was it most like? | 4,798 | 4,798 | 4,798 | 4,798 | 100% | 0 | 0 | 0 |
| What did you notice about its body? | 317 | 317 | 317 | 317 | 100% | 0 | 4,481 | 0 |
| What shape was its body? | 4,798 | 4,514 | 4,514 | 4,514 | 94% | 284 | 0 | 0 |
| What was the main colour of its body? | 4,798 | 2,909 | 3,323 | 3,611 | 75% | 1,187 | 0 | 50 |
| What colour was its tail? | 4,481 | 251 | 483 | 655 | 15% | 3,826 | 317 | 10 |
| What colour were its fins? | 4,104 | 279 | 666 | 892 | 22% | 3,212 | 694 | 19 |
| What colour was its head? | 4,481 | 109 | 329 | 441 | 10% | 4,040 | 317 | 6 |
| What markings did it have? | 4,798 | 2,883 | 3,140 | 3,367 | 70% | 1,431 | 0 | 0 |
| Which way did the stripes run? | 2,402 | 345 | 1,209 | 1,403 | 58% | 999 | 2,396 | 0 |
| About how many stripes were there? | 2,402 | 106 | 944 | 1,195 | 50% | 1,207 | 2,396 | 0 |
| What colour were the stripes? | 2,402 | 792 | 1,602 | 1,841 | 77% | 561 | 2,396 | 0 |
| About how many spots were there? | 2,233 | 65 | 571 | 772 | 35% | 1,461 | 2,565 | 0 |
| What colour were the spots? | 2,233 | 311 | 1,415 | 1,712 | 77% | 521 | 2,565 | 0 |
| Where were the spots? | 2,233 | 10 | 843 | 1,071 | 48% | 1,162 | 2,565 | 0 |
| What shape was the end of its tail? | 4,104 | 1,895 | 1,895 | 2,133 | 52% | 1,971 | 694 | 0 |
| What was its nose like? | 4,481 | 357 | 393 | 433 | 10% | 4,048 | 317 | 0 |
| Did it have whiskers under its mouth? | 4,481 | 62 | 70 | 74 | 2% | 4,407 | 317 | 0 |
| Did it have long spines? | 4,798 | 337 | 337 | 337 | 7% | 4,461 | 0 | 0 |
| Was there anything on its head? | 4,481 | 549 | 559 | 564 | 13% | 3,917 | 317 | 0 |
| Did it have long feelers? | 317 | 133 | 133 | 133 | 42% | 184 | 4,481 | 0 |
| Did it have claws? | 317 | 44 | 44 | 44 | 14% | 273 | 4,481 | 0 |
| About how long was it? | 4,798 | 4,558 | 4,558 | 4,558 | 95% | 240 | 0 | 0 |
| Where was it? | 4,798 | 4,225 | 4,257 | 4,267 | 89% | 531 | 0 | 0 |
| What was it doing? | 4,798 | 2,604 | 2,939 | 2,992 | 62% | 1,806 | 0 | 0 |
| Was it alone? | 4,798 | 1,678 | 1,862 | 1,963 | 41% | 2,835 | 0 | 0 |
| About how deep were you? | 4,798 | 3,797 | 3,797 | 3,797 | 79% | 1,001 | 0 | 0 |
| What colour were its legs or claws? | 133 | 3 | 3 | 15 | 11% | 118 | 4,665 | 1 |

Species with a research file nobody has listed for use yet: 0.

## Use

- **Divides**: of all pairs of species with a value, the share that could not give the same answer.
- **Look-alikes told apart**: pairs from the 2,685 in `Distinctions.jsonl` where both have a value, and how many of those differ.
- **Asked, moved up, moved down**: in the 80 synthetic conversations. Up means the described species rose after the answer.

| Question | Divides | Look-alikes told apart | Asked | Answered | Moved up | Moved down |
|---|---:|---:|---:|---:|---:|---:|
| What markings did it have? | 20% | 62 of 2,564 | 53 | 47 | 26 | 12 |
| What was the main colour of its body? | 63% | 1,349 of 2,680 | 43 | 43 | 24 | 12 |
| What shape was its body? | 45% | 94 of 2,670 | 38 | 34 | 12 | 8 |
| About how long was it? | 1% | 0 of 2,640 | 29 | 28 | 18 | 3 |
| What shape was the end of its tail? | 58% | 325 of 1,666 | 26 | 10 | 5 | 4 |
| What colour was its tail? | 74% | 311 of 498 | 22 | 15 | 8 | 7 |
| What colour were its fins? | 69% | 379 of 728 | 22 | 7 | 0 | 7 |
| What colour were the stripes? | 53% | 469 of 1,746 | 15 | 15 | 13 | 0 |
| Where was it? | 26% | 82 of 2,536 | 15 | 14 | 6 | 1 |
| What colour were the spots? | 51% | 510 of 1,221 | 13 | 13 | 9 | 1 |
| What was its nose like? | 38% | 3 of 71 | 13 | 3 | 1 | 1 |
| Which was it most like? | 29% | 0 of 2,685 | 12 | 12 | 8 | 0 |
| Which way did the stripes run? | 46% | 335 of 1,267 | 10 | 10 | 5 | 1 |
| About how many stripes were there? | 64% | 585 of 1,185 | 10 | 9 | 3 | 3 |
| Where were the spots? | 59% | 197 of 601 | 7 | 5 | 4 | 0 |
| What did you notice about its body? | 60% | 0 of 11 | 5 | 5 | 2 | 0 |
| What colour was its head? | 78% | 151 of 243 | 4 | 3 | 2 | 1 |
| Was there anything on its head? | 21% | 2 of 123 | 3 | 1 | 1 | 0 |
| About how many spots were there? | 32% | 111 of 485 | 2 | 2 | 0 | 1 |
| Did it have long spines? | 0% | 0 of 99 | 2 | 2 | 0 | 0 |
| What was it doing? | 48% | 35 of 1,291 | 2 | 2 | 0 | 0 |
| Was it alone? | 46% | 241 of 1,294 | 2 | 2 | 0 | 0 |
| Did it have claws? | 0% | 0 of 0 | 1 | 1 | 1 | 0 |
| Did it have whiskers under its mouth? | 0% | 0 of 62 | 0 | 0 | 0 | 0 |
| Did it have long feelers? | 0% | 0 of 8 | 0 | 0 | 0 | 0 |
| About how deep were you? | 9% | 47 of 2,217 | 0 | 0 | 0 | 0 |
| What colour were its legs or claws? | 59% | 2 of 2 | 0 | 0 | 0 | 0 |

## Where each question is weakest

Groups of ten or more species it applies to, least recorded first.

| Question | Groups |
|---|---|
| What shape was its body? | mollusk 0 of 93, seahorse 0 of 27, squid 0 of 17, octopus 0 of 10 |
| What was the main colour of its body? | squid 10 of 17, mollusk 60 of 93, eel 204 of 311, crustacean 93 of 133 |
| What colour was its tail? | seahorse 0 of 27, eel 2 of 311, shark 3 of 88, ray 9 of 66 |
| What colour were its fins? | seahorse 0 of 27, shark 12 of 88, fish 880 of 3,989 |
| What colour was its head? | shark 0 of 88, seahorse 0 of 27, ray 1 of 66, eel 18 of 311 |
| What markings did it have? | mollusk 28 of 93, squid 6 of 17, crustacean 55 of 133, sea cucumber 19 of 37 |
| Which way did the stripes run? | mollusk 1 of 20, ray 3 of 24, seahorse 4 of 16, shark 9 of 28 |
| About how many stripes were there? | mollusk 1 of 20, seahorse 2 of 16, crustacean 5 of 35, eel 12 of 59 |
| What colour were the stripes? | mollusk 5 of 20, sea cucumber 4 of 10, ray 11 of 24, crustacean 18 of 35 |
| About how many spots were there? | sea cucumber 0 of 14, mollusk 0 of 11, eel 10 of 122, ray 3 of 33 |
| What colour were the spots? | mollusk 6 of 11, seahorse 9 of 13, eel 89 of 122, fish 1505 of 1,969 |
| Where were the spots? | seahorse 3 of 13, mollusk 3 of 11, crustacean 9 of 32, sea cucumber 4 of 14 |
| What shape was the end of its tail? | seahorse 0 of 27, shark 4 of 88, fish 2129 of 3,989 |
| What was its nose like? | eel 7 of 311, fish 344 of 3,989, ray 18 of 66, shark 37 of 88 |
| Did it have whiskers under its mouth? | ray 0 of 66, seahorse 0 of 27, eel 1 of 311, fish 65 of 3,989 |
| Did it have long spines? | squid 0 of 17, octopus 0 of 10, eel 1 of 311, mollusk 2 of 93 |
| Was there anything on its head? | shark 0 of 88, seahorse 0 of 27, eel 1 of 311, ray 4 of 66 |
| Did it have long feelers? | mollusk 0 of 93, sea cucumber 0 of 37, squid 0 of 17, octopus 0 of 10 |
| Did it have claws? | mollusk 0 of 93, sea cucumber 0 of 37, squid 0 of 17, octopus 0 of 10 |
| About how long was it? | ray 41 of 66, crustacean 91 of 133, mollusk 75 of 93, sea cucumber 33 of 37 |
| Where was it? | shark 65 of 88, crustacean 101 of 133, squid 14 of 17, fish 3533 of 3,989 |
| What was it doing? | seahorse 1 of 27, shark 48 of 88, fish 2352 of 3,989, crustacean 80 of 133 |
| Was it alone? | mollusk 10 of 93, crustacean 15 of 133, eel 41 of 311, sea cucumber 6 of 37 |
| About how deep were you? | eel 202 of 311, fish 3145 of 3,989, mollusk 76 of 93, ray 55 of 66 |
| What colour were its legs or claws? | crustacean 15 of 133 |
