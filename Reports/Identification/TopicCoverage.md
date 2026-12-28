# What the follow-up questions can read

For each of the 28 questions and each of the 4,798 species, what the app's own code finds. Made by
`Tools/Identification/topic_coverage.py`; don't edit it by hand. Figures for programs: [TopicCoverage.json](TopicCoverage.json).

**Unknown means not recorded, never "no".** Questions about stripes count only species with recorded stripes, and spots likewise.
Nothing here was reviewed by a person.

## Coverage

| Question | Applies to | Records alone | Before this pass | Now | Share | Unknown | Doesn't apply | Sources disagree |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Which was it most like? | 4,798 | 4,798 | 4,798 | 4,798 | 100% | 0 | 0 | 0 |
| What did you notice about its body? | 317 | 317 | 317 | 317 | 100% | 0 | 4,481 | 0 |
| What shape was its body? | 4,798 | 4,514 | 4,514 | 4,514 | 94% | 284 | 0 | 0 |
| What was the main colour of its body? | 4,798 | 2,908 | 3,611 | 3,662 | 76% | 1,136 | 0 | 50 |
| What colour was its tail? | 4,481 | 251 | 655 | 871 | 19% | 3,610 | 317 | 10 |
| What colour were its fins? | 4,104 | 279 | 892 | 999 | 24% | 3,105 | 694 | 19 |
| What colour was its head? | 4,481 | 109 | 441 | 482 | 11% | 3,999 | 317 | 6 |
| What markings did it have? | 4,798 | 2,886 | 3,367 | 3,387 | 71% | 1,411 | 0 | 0 |
| Which way did the stripes run? | 2,409 | 345 | 1,403 | 1,413 | 59% | 996 | 2,389 | 0 |
| About how many stripes were there? | 2,409 | 106 | 1,195 | 1,203 | 50% | 1,206 | 2,389 | 0 |
| What colour were the stripes? | 2,409 | 793 | 1,841 | 1,863 | 77% | 546 | 2,389 | 0 |
| About how many spots were there? | 2,246 | 65 | 772 | 779 | 35% | 1,467 | 2,552 | 0 |
| What colour were the spots? | 2,246 | 311 | 1,712 | 1,731 | 77% | 515 | 2,552 | 0 |
| Where were the spots? | 2,246 | 10 | 1,071 | 1,082 | 48% | 1,164 | 2,552 | 0 |
| What shape was the end of its tail? | 4,104 | 1,895 | 2,133 | 2,133 | 52% | 1,971 | 694 | 0 |
| What was its nose like? | 4,481 | 357 | 433 | 433 | 10% | 4,048 | 317 | 0 |
| Did it have whiskers under its mouth? | 4,481 | 62 | 74 | 74 | 2% | 4,407 | 317 | 0 |
| Did it have long spines? | 4,798 | 337 | 337 | 337 | 7% | 4,461 | 0 | 0 |
| Was there anything on its head? | 4,481 | 549 | 564 | 564 | 13% | 3,917 | 317 | 0 |
| Did it have long feelers? | 317 | 133 | 133 | 133 | 42% | 184 | 4,481 | 0 |
| Did it have claws? | 317 | 44 | 44 | 44 | 14% | 273 | 4,481 | 0 |
| About how long was it? | 4,798 | 4,558 | 4,558 | 4,558 | 95% | 240 | 0 | 0 |
| Where was it? | 4,798 | 4,225 | 4,267 | 4,267 | 89% | 531 | 0 | 0 |
| What was it doing? | 4,798 | 2,604 | 2,992 | 2,992 | 62% | 1,806 | 0 | 0 |
| Was it alone? | 4,798 | 1,678 | 1,963 | 1,963 | 41% | 2,835 | 0 | 0 |
| About how deep were you? | 4,798 | 3,797 | 3,797 | 3,797 | 79% | 1,001 | 0 | 0 |
| What colour were its legs or claws? | 133 | 3 | 15 | 19 | 14% | 114 | 4,665 | 1 |
| Did its fins have tips or edges in another colour? | 4,104 | 187 | 430 | 443 | 11% | 3,661 | 694 | 0 |

Species with a research file nobody has listed for use yet: 0.

## Use

- **Divides**: of all pairs of species with a value, the share that could not give the same answer.
- **Look-alikes told apart**: pairs from the 2,961 in `Distinctions.jsonl` where both have a value, and how many of those differ.
- **Asked, moved up, moved down**: in the 80 synthetic conversations. Up means the described species rose after the answer.

| Question | Divides | Look-alikes told apart | Asked | Answered | Moved up | Moved down |
|---|---:|---:|---:|---:|---:|---:|
| What markings did it have? | 20% | 83 of 2,804 | 49 | 43 | 17 | 3 |
| What was the main colour of its body? | 63% | 1,501 of 2,956 | 43 | 43 | 21 | 13 |
| What colour was its tail? | 75% | 570 of 897 | 38 | 21 | 11 | 5 |
| About how long was it? | 1% | 0 of 2,907 | 38 | 36 | 15 | 2 |
| What shape was its body? | 45% | 100 of 2,937 | 35 | 31 | 11 | 7 |
| Where was it? | 26% | 92 of 2,802 | 26 | 26 | 10 | 1 |
| Was it alone? | 46% | 238 of 1,437 | 13 | 13 | 6 | 1 |
| Which was it most like? | 29% | 0 of 2,961 | 12 | 12 | 9 | 0 |
| What colour were the stripes? | 53% | 507 of 1,859 | 12 | 12 | 8 | 0 |
| What colour were the spots? | 51% | 536 of 1,308 | 12 | 12 | 9 | 0 |
| What shape was the end of its tail? | 58% | 350 of 1,794 | 12 | 3 | 1 | 1 |
| What colour were its fins? | 69% | 490 of 952 | 9 | 4 | 1 | 3 |
| What was its nose like? | 38% | 3 of 89 | 9 | 2 | 2 | 0 |
| Which way did the stripes run? | 46% | 329 of 1,314 | 8 | 8 | 5 | 1 |
| Did its fins have tips or edges in another colour? | 61% | 111 of 276 | 8 | 0 | 0 | 0 |
| About how many stripes were there? | 64% | 610 of 1,229 | 7 | 7 | 3 | 2 |
| Where were the spots? | 59% | 210 of 630 | 7 | 5 | 3 | 0 |
| What did you notice about its body? | 60% | 0 of 24 | 5 | 5 | 2 | 1 |
| What colour was its head? | 78% | 183 of 287 | 4 | 4 | 1 | 0 |
| Was there anything on its head? | 21% | 5 of 154 | 3 | 0 | 0 | 0 |
| What was it doing? | 48% | 38 of 1,429 | 2 | 2 | 1 | 0 |
| About how many spots were there? | 32% | 125 of 523 | 1 | 1 | 0 | 1 |
| Did it have whiskers under its mouth? | 0% | 0 of 69 | 0 | 0 | 0 | 0 |
| Did it have long spines? | 0% | 0 of 111 | 0 | 0 | 0 | 0 |
| Did it have long feelers? | 0% | 0 of 16 | 0 | 0 | 0 | 0 |
| Did it have claws? | 0% | 0 of 1 | 0 | 0 | 0 | 0 |
| About how deep were you? | 9% | 51 of 2,460 | 0 | 0 | 0 | 0 |
| What colour were its legs or claws? | 59% | 3 of 4 | 0 | 0 | 0 | 0 |

## Where each question is weakest

Groups of ten or more species it applies to, least recorded first.

| Question | Groups |
|---|---|
| What shape was its body? | mollusk 0 of 93, seahorse 0 of 27, squid 0 of 17, octopus 0 of 10 |
| What was the main colour of its body? | squid 10 of 17, mollusk 63 of 93, eel 211 of 311, crustacean 97 of 133 |
| What colour was its tail? | seahorse 0 of 27, eel 2 of 311, shark 4 of 88, ray 9 of 66 |
| What colour were its fins? | seahorse 0 of 27, shark 13 of 88, fish 986 of 3,989 |
| What colour was its head? | shark 0 of 88, seahorse 0 of 27, ray 1 of 66, eel 20 of 311 |
| What markings did it have? | mollusk 29 of 93, squid 6 of 17, crustacean 58 of 133, sea cucumber 19 of 37 |
| Which way did the stripes run? | mollusk 1 of 21, ray 3 of 24, seahorse 4 of 16, shark 9 of 28 |
| About how many stripes were there? | mollusk 1 of 21, seahorse 2 of 16, crustacean 5 of 35, eel 12 of 59 |
| What colour were the stripes? | mollusk 6 of 21, sea cucumber 4 of 10, ray 11 of 24, crustacean 18 of 35 |
| About how many spots were there? | sea cucumber 0 of 14, mollusk 0 of 11, eel 10 of 123, ray 3 of 34 |
| What colour were the spots? | mollusk 6 of 11, seahorse 9 of 13, eel 93 of 123, fish 1515 of 1,977 |
| Where were the spots? | crustacean 9 of 35, mollusk 3 of 11, sea cucumber 4 of 14, seahorse 4 of 13 |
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
| What colour were its legs or claws? | crustacean 19 of 133 |
| Did its fins have tips or edges in another colour? | seahorse 0 of 27, fish 415 of 3,989, shark 28 of 88 |
