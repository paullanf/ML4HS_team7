# ML4HS_team7 — Bedtime screens and sleep

**Course:** Machine Learning for Understanding Humans and Society (ML4HS), final project
**Team 7:** Paul (data pipeline) · Wuqihuan (class charts) · Nese (KISDI comparison) · Sylvanna (interpretation & limitation cards) · Nathan (Shiny app) · everyone (presentation, AI use log)

## Question

> **Do screens at bedtime go with shorter sleep, and does it depend on the type of media?**
> We focus on short-form video (Shorts, Reels, TikTok) compared with other screens.

Dashboard sentence: *This dashboard helps students understand how their bedtime screen habits relate to how long they sleep, so that they can judge which habits are worth changing, and which are not.*

## Data

| Source | Unit | Used for | File |
|---|---|---|---|
| Class self-logging data | student-day (log) | Main evidence | `Daily Logs_261122.csv` |
| KISDI 2025 time-use diary (unweighted teaching extract) | person-day, 96 × 15-min slots | Context only, never merged with class rows | `d25v32_KMP_csv.csv` (optional) |

**Data freeze:** 2026-11-22. Logs from 2026-08-31 to 2026-11-22 (83-day window, same rule as the course script).

## How to run

1. Put `team7_analysis.R` and the CSV files in the same folder (or the CSVs in `./data` or `../04_data`).
2. In RStudio, open the script and click **Source**, or in a terminal: `Rscript team7_analysis.R`.
3. Results appear in the console and in `./outputs/`.

Base R only (tested with R 4.3.3), so there are no packages to install. No absolute paths are used. If the KISDI file is missing, section 6 is skipped and everything else still runs.

## Method

1. **Cleaning.** Keep the freeze window. Keep one log per student-day (the latest submission). Set `sleep_hours` values outside 0–24 to missing.
2. **Night groups**, built from the `bedtime_*` flags:
   - *No screen*: no screen media ticked at bedtime
   - *Screen, no short-form*: at least one screen (TV/OTT, long-form, SNS, messenger, game, webtoon, news, AI), but no short-form
   - *Short-form*: `bedtime_shortform` ticked
   - Music and reading are not counted as screens.
   - Logs where the whole media section is empty are excluded, because their "false" values may be defaults rather than answers.
3. **Chart 1:** mean sleep per group. Each student's nights are averaged first, so each student counts once.
4. **Chart 2 (main evidence):** within-student difference. For each student, mean sleep on short-form nights minus mean sleep on no-screen nights. This removes stable differences between people, such as schedule or chronotype.
5. **Model:** `lm(sleep ~ group + student)`, a student fixed-effects model. A second version adds `day_type` (exam, deadline, social…).
6. **Extras:** dose (number of screen types at bedtime) and the sleep → focus link.
7. **KISDI context:** for ages 18–29, the % of nights where a smartphone was the primary medium in the last awake hour before sleep, and the length of the night's sleep bout with vs. without it. Sleep onset follows the course rule: the first awake → asleep switch between 20:00 and 05:45, followed by at least 1 h of sleep. KISDI is shown side by side with the class figures and never merged with them.

**Open question for the professor:** which night does `sleep_hours` describe? Set `sleep_alignment` at the top of the script to `"same_row"` (default) or `"next_log"` (sleep from the next day's log). The conclusion is the same under both settings (see below).

## Main results (freeze 2026-11-22, same-row alignment)

- 2,821 nights from 50 students: 23% no screen, 55% screen without short-form, 22% short-form.
- Mean sleep per student: 6.79 h (no screen), 7.01 h (other screen), 7.09 h (short-form).
- Within the same student (33 students with both kinds of night), short-form nights had a median of **+33 min** more logged sleep than no-screen nights. 30% of these students slept less on short-form nights.
- Fixed-effects model: short-form +16 min (95% CI 1 to 30). After controlling for day type: +11 min (−3 to 26).
- With `next_log` alignment, the differences stay small and positive (short-form +11 min, CI −5 to 26).
- No meaningful link between bedtime group and focus (≤ 0.04 points on a 1–5 scale).

**Claim (draft):** *In our class logs, nights with bedtime screens, including short-form video, did not coincide with shorter logged sleep, and the same students often logged slightly more. Compared with KISDI, bedtime screens are common in both groups. This does not show that screens are harmless for sleep: the class data record sleep duration, not sleep quality or sleep timing.*

## Limitations (show next to the charts)

- **Measurement:** sleep hours are self-reported from memory and rounded, mostly to whole hours. Bedtime screens are yes/no only, with no duration.
- **"No screen" may mean "not answered":** unticked boxes can be defaults left as they were.
- **Direction:** on free days (weekends, no class next morning), students may both sleep longer and use screens in bed. A free schedule could drive both.
- **Timing, not duration:** screens may delay bedtime and still leave total hours unchanged. We have no bedtime or wake time.
- **Sample:** about 50 students from one class, unequal numbers of logs per student. Not representative of all students.
- **KISDI:** different people, dates and measures (15-min diary slots vs. self-reported hours; smartphone as primary medium vs. any screen in bed). Use it as a *contextual reference*, not as a match.
- **Model CIs** assume nights are independent, so the true uncertainty is wider.

## Outputs (`./outputs`, all aggregates)

| File | Content |
|---|---|
| `chart1_sleep_by_group.png` | Mean sleep by bedtime group |
| `chart2_within_student.png` | Within-student difference histogram |
| `chart3_dose.png` | Sleep vs. number of bedtime screen types |
| `class_group_summary.csv`, `class_within_student.csv`, `class_model.csv`, `class_dose.csv` | Tables for the dashboard |
| `class_within_student_values.csv` | Anonymous, shuffled per-student differences (for the histogram) |
| `context_class_vs_kisdi.csv` | Side-by-side context card |
| `session_info.txt` | R version, for reproducibility |

## Privacy and ethics

- No student IDs in any output. The per-student values are shuffled and carry no identifier.
- Groups with fewer than 5 students are suppressed (`min_cell`).
- No diagnosis, ranking or causal claims.

## Submission folder structure

```
01_report/        final report (PDF/DOCX)
02_dashboard/     Shiny app + README
03_code/          team7_analysis.R
04_data/          processed aggregates (outputs/*.csv), no raw identifiers
05_ai_log/        AI use log: prompt, output, modifications, verification
06_reflection/    individual reflection forms
```

## AI use

Parts of this README and of `team7_analysis.R` were drafted with Claude (Anthropic). The team verified the script by running it on the frozen data, checking group counts by hand, and testing the KISDI section on a mock file. Record the details in `05_ai_log/`.