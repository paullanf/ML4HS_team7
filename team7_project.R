# ML4HS Team 7 | Bedtime screens and sleep
# Question: Do screens at bedtime go with shorter sleep, and does it depend on
#           the type of media (short-form video vs other screens)?
#
# Base R only. Open in RStudio and click Source, or run:  Rscript team7_analysis.R
# Inputs (same folder, ./data, or ../04_data):
#   Daily Logs_261122.csv          class self-logging data (required)
#   d25v32_KMP_csv.csv             KISDI 2025 time-use diary (optional, section 6)
# Outputs go to ./outputs: PNG charts + aggregate CSVs for the dashboard.
# No student IDs are written to any output file.

# 0 | SETTINGS -----------------------------------------------------------------
freeze      <- as.Date("2026-11-22")  # data freeze date (same as course script)
window_days <- 83                     # keep logs from freeze-83 to freeze
# Which night does sleep_hours describe? (open question for the professor)
#   "same_row": sleep_hours on the same log as the bedtime answers
#   "next_log": bedtime answers on day D, sleep_hours logged on day D+1
sleep_alignment <- "same_row"
min_cell    <- 5      # suppress any group with fewer people than this
kisdi_age   <- c(18, 29)
colors      <- c(none = "#8C8C8C", other = "#007C83", short = "#AC4E1D")
group_labels <- c(none = "No screen", other = "Screen, no short-form",
                  short = "Short-form")

find_file <- function(name) {
  hits <- file.path(c(".", "data", "../04_data", "04_data"), name)
  hits <- hits[file.exists(hits)]
  if (length(hits)) hits[1] else NA_character_
}
class_path <- find_file("Daily Logs_261122.csv")
if (is.na(class_path) && interactive()) {
  message("Select 'Daily Logs_261122.csv'")
  class_path <- file.choose()
}
stopifnot(!is.na(class_path))
dir.create("outputs", showWarnings = FALSE)
save_png <- function(file, expr, w = 900, h = 600) {
  png(file.path("outputs", file), width = w, height = h, res = 120)
  on.exit(dev.off())
  expr
}

# 1 | LOAD AND CLEAN CLASS LOGS ------------------------------------------------
raw <- read.csv(class_path, na.strings = c("", "null", "NA"), check.names = FALSE,
                fileEncoding = "UTF-8", stringsAsFactors = FALSE)
names(raw)[1] <- sub("^[^A-Za-z0-9_]+", "", names(raw)[1])  # strip BOM if any
cat("Raw rows:", nrow(raw), "| students:", length(unique(raw$student_id)), "\n")

logs <- raw
logs$date <- as.Date(logs$log_date)
logs <- subset(logs, !is.na(student_id) & !is.na(date) &
                 date >= freeze - window_days & date <= freeze)
# One log per student-day: keep the most recent submission.
logs <- logs[order(logs$created_at, na.last = FALSE), ]
dup <- duplicated(logs[c("student_id", "date")], fromLast = TRUE)
cat("Duplicate student-days removed:", sum(dup), "\n")
logs <- logs[!dup, ]

logs$sleep <- suppressWarnings(as.numeric(logs$sleep_hours))
logs$sleep[!(logs$sleep >= 0 & logs$sleep <= 24)] <- NA
logs$focus <- suppressWarnings(as.numeric(logs$focus))

# Bedtime media are TRUE/FALSE flags. Music and reading are not counted as screens.
bed_cols    <- grep("^bedtime_", names(logs), value = TRUE)
screen_cols <- setdiff(bed_cols, c("bedtime_music", "bedtime_reading"))
as_flag <- function(x) ifelse(is.na(x), NA, tolower(as.character(x)) == "true")
for (v in bed_cols) logs[[v]] <- as_flag(logs[[v]])

# "false" may be a default value when the media section was skipped. A log
# counts as answered only if at least one media_* time field was filled in.
media_cols <- grep("^media_", names(logs), value = TRUE)
logs$media_answered <- rowSums(!is.na(logs[media_cols])) > 0
logs$n_screens <- rowSums(logs[screen_cols] == TRUE, na.rm = TRUE)
logs$group <- with(logs, ifelse(!media_answered | is.na(bedtime_shortform), NA,
                                ifelse(bedtime_shortform, "short",
                                       ifelse(n_screens > 0, "other", "none"))))
logs$group <- factor(logs$group, levels = names(group_labels))
cat("Logs without a media answer (excluded from groups):",
    sum(!logs$media_answered), "\n")

# Align the night: optionally take sleep_hours from the next day's log.
if (sleep_alignment == "next_log") {
  key  <- paste(logs$student_id, logs$date)
  nxt  <- match(paste(logs$student_id, logs$date + 1), key)
  logs$sleep <- logs$sleep[nxt]
  cat("Using next-day sleep_hours; nights with a next-day log:", sum(!is.na(nxt)), "\n")
}

nights <- subset(logs, !is.na(group) & !is.na(sleep))
cat("\nAnalysable nights:", nrow(nights), "| students:",
    length(unique(nights$student_id)), "\n")
print(table(nights$group))


# 2 | CHART 1: HOW MUCH SLEEP AFTER EACH KIND OF BEDTIME? ---------------------
# Per-student means first (one vote per student), then the class average.
per_student <- aggregate(sleep ~ student_id + group, nights, mean)

group_levels <- names(group_labels)
summary_tab <- do.call(rbind, lapply(group_levels, function(g) {
  student_values <- per_student$sleep[per_student$group == g]
  night_values <- nights$sleep[nights$group == g]
  n_students <- length(student_values)
  n_nights <- length(night_values)
  enough_data <- n_students >= min_cell

  data.frame(
    group = unname(group_labels[[g]]),
    students = if (enough_data) n_students else NA_integer_,
    nights = if (enough_data) n_nights else NA_integer_,
    pct_nights = if (enough_data && nrow(nights) > 0) {
      round(100 * n_nights / nrow(nights), 1)
    } else {
      NA_real_
    },
    mean_hours_per_student = if (enough_data) round(mean(student_values), 2) else NA_real_,
    median_hours_per_night = if (enough_data) round(median(night_values), 2) else NA_real_
  )
}))

cat("\nSleep by bedtime group (student means, then averaged):\n")
print(summary_tab, row.names = FALSE)
write.csv(summary_tab, "outputs/class_group_summary.csv", row.names = FALSE)

plot_groups <- function() {
  bar_values <- summary_tab$mean_hours_per_student
  bar_colors <- unname(colors[group_levels])

  b <- barplot(
    bar_values,
    names.arg = summary_tab$group,
    col = bar_colors,
    ylim = c(0, 9),
    ylab = "Mean hours of sleep (per student)",
    main = "Hours of sleep by bedtime screen group"
  )

  for (i in seq_along(b)) {
    if (is.na(bar_values[i])) {
      text(b[i], 0.3, "人数不足", cex = 0.8)
    } else {
      text(
        b[i], bar_values[i],
        sprintf("%.2f h\n%d students", bar_values[i], summary_tab$students[i]),
        pos = 3, cex = 0.8
      )
    }
  }
}

plot_groups()
save_png("chart1_sleep_by_group.png", plot_groups())

# 3 | CHART 2: SAME STUDENT, DIFFERENT NIGHTS ---------------------------------
# For each student: mean sleep on short-form nights minus mean on no-screen nights.
# This removes stable differences between people (chronotype, schedule, ...).
wide <- tapply(nights$sleep, list(nights$student_id, nights$group), mean)
within <- function(a, b) { x <- 60 * (wide[, a] - wide[, b]); x[is.finite(x)] }
diff_short <- within("short", "none")
diff_other <- within("other", "none")
diff_sf_vs_other <- within("short", "other")
within_tab <- data.frame(
  comparison = c("Short-form minus no screen", "Other screen minus no screen",
                 "Short-form minus other screen"),
  students = c(length(diff_short), length(diff_other), length(diff_sf_vs_other)),
  median_minutes = round(c(median(diff_short), median(diff_other), median(diff_sf_vs_other))),
  mean_minutes = round(c(mean(diff_short), mean(diff_other), mean(diff_sf_vs_other))),
  pct_students_less_sleep = round(100 * c(mean(diff_short < 0), mean(diff_other < 0),
                                          mean(diff_sf_vs_other < 0))))
cat("\nWithin-student differences (minutes of sleep):\n")
print(within_tab, row.names = FALSE)
write.csv(within_tab, "outputs/class_within_student.csv", row.names = FALSE)
# Anonymous distribution for the dashboard histogram: values only, shuffled.
set.seed(7)
write.csv(data.frame(diff_minutes = round(sample(unname(diff_short)))),
          "outputs/class_within_student_values.csv", row.names = FALSE)

plot_within <- function() {
  lim <- max(240, ceiling(max(abs(diff_short)) / 30) * 30)
  hist(diff_short, breaks = seq(-lim, lim, 30), col = colors["short"], border = "white",
       xlab = "Short-form nights minus no-screen nights (minutes of sleep)",
       ylab = "Students",
       main = sprintf("Same student, different nights (n = %d students)", length(diff_short)))
  abline(v = 0, lty = 2)
  abline(v = median(diff_short), lwd = 2)
  legend("topright", c("No difference", sprintf("Median: %+.0f min", median(diff_short))),
         lty = c(2, 1), lwd = c(1, 2), bty = "n")
}
plot_within()
save_png("chart2_within_student.png", plot_within())

# 4 | MODEL: STUDENT FIXED EFFECTS (+ DAY TYPE) -------------------------------
# Each coefficient compares a group with no-screen nights for the SAME student.
# Model B also holds day type (exam, deadline, social, ...) constant.
nights$student <- factor(nights$student_id)
nights$day_type <- factor(ifelse(is.na(nights$day_type), "missing", nights$day_type))
fit_a <- lm(sleep ~ group + student, data = nights)
fit_b <- lm(sleep ~ group + day_type + student, data = nights)
coef_tab <- function(fit, label) {
  ci <- confint(fit)[c("groupother", "groupshort"), ]
  data.frame(model = label, term = c("Screen, no short-form", "Short-form"),
             minutes = round(60 * coef(fit)[c("groupother", "groupshort")]),
             ci_low = round(60 * ci[, 1]), ci_high = round(60 * ci[, 2]),
             row.names = NULL)
}
model_tab <- rbind(coef_tab(fit_a, "A: student"), coef_tab(fit_b, "B: student + day type"))
cat("\nDifference vs no-screen nights, same student (minutes, 95% CI):\n")
print(model_tab, row.names = FALSE)
cat("Note: CIs assume independent nights; nights of one student are correlated,",
    "so true uncertainty is wider.\n")
write.csv(model_tab, "outputs/class_model.csv", row.names = FALSE)

# 5 | EXTRAS: DOSE AND THE SLEEP -> FOCUS CHAIN --------------------------------
# Dose: number of screen types at bedtime, centred on each student's own mean.
nights$sleep_c <- nights$sleep - ave(nights$sleep, nights$student_id)
nights$dose <- cut(nights$n_screens, c(-Inf, 0, 1, 2, Inf), labels = c("0", "1", "2", "3+"))
dose_tab <- data.frame(screens = levels(nights$dose),
                       nights = as.integer(table(nights$dose)),
                       minutes_vs_own_average = round(60 * tapply(nights$sleep_c, nights$dose, mean)))
cat("\nDose: sleep vs the student's own average, by number of bedtime screen types\n")
print(dose_tab, row.names = FALSE)
write.csv(dose_tab, "outputs/class_dose.csv", row.names = FALSE)
plot_dose <- function() {
  b <- barplot(dose_tab$minutes_vs_own_average, names.arg = dose_tab$screens,
               col = colors["other"], ylim = range(c(-30, 30, dose_tab$minutes_vs_own_average)),
               xlab = "Number of screen types at bedtime",
               ylab = "Minutes vs student's own average",
               main = "More bedtime screens, less sleep? (within student)")
  abline(h = 0)
  text(b, dose_tab$minutes_vs_own_average, paste0("n=", dose_tab$nights),
       pos = ifelse(dose_tab$minutes_vs_own_average >= 0, 3, 1), cex = .8)
}
plot_dose()
save_png("chart3_dose.png", plot_dose())

# Chain: is focus lower on short-form nights' log? (association only)
focus_fit <- lm(focus ~ group + student, data = subset(nights, is.finite(focus)))
cat("\nFocus (1-5) vs no-screen days, same student:\n")
print(round(coef(focus_fit)[c("groupother", "groupshort")]， 2))

# 6 | KISDI CONTEXT (optional, never merged with class rows) -------------------
# Indicator: among KISDI respondents aged 18-29, the share of nights where a
# smartphone was the primary medium in the last awake hour before sleep, and
# the length of the night's sleep bout with vs without it.
kisdi_path <- find_file("d25v32_KMP_csv.csv")
kisdi_tab <- NULL
if (is.na(kisdi_path)) {
  message("KISDI diary file not found: skipping section 6.")
} else {
  hdr <- names(read.csv(kisdi_path, nrows = 0, check.names = FALSE, fileEncoding = "latin1"))
  hdr[1] <- sub("^[^A-Za-z0-9_]+", "", hdr[1], useBytes = TRUE)
  ma <- paste0("d25MA", 1:96); sl <- paste0("d25s", 1:96)
  keep <- c("pid", "d25m1", "d25age1", ma, sl)
  stopifnot(all(keep %in% hdr))
  k <- read.csv(kisdi_path, col.names = hdr, check.names = FALSE, fileEncoding = "latin1",
                colClasses = ifelse(hdr %in% keep, "character", "NULL"),
                na.strings = c("", ".", "null", "NA"), strip.white = TRUE)
  k$day <- as.integer(k$d25m1)
  k$age <- as.integer(k$d25age1)
  slots <- function(cols, valid) {
    x <- as.matrix(k[cols]); storage.mode(x) <- "integer"
    x[!(x %in% valid)] <- NA_integer_; x
  }
  media <- slots(ma, 0:43)   # 19 = smartphone (KISDI codebook v32)
  sleep <- slots(sl, 0:1)    # 1 = asleep
  nxt <- match(paste(k$pid, k$day + 1), paste(k$pid, k$day))
  pairs <- which(!is.na(nxt) & k$age >= kisdi_age[1] & k$age <= kisdi_age[2])
  # Same rule as course script section 3: first awake -> asleep switch between
  # 20:00 and 05:45 followed by >= 4 asleep slots; preceding hour observed and awake.
  night <- function(i) {
    z <- c(sleep[i, ], sleep[nxt[i], ]); m <- c(media[i, ], media[nxt[i], ])
    for (s in 81:120) {
      if (isTRUE(z[s - 1] == 0 && all(z[s:(s + 3)] == 1))) {
        prior <- (s - 4):(s - 1)
        if (!isTRUE(all(z[prior] == 0)) || anyNA(m[prior])) break
        run <- rle(z[s:length(z)])  # length of the sleep bout that starts here
        return(c(15 * sum(m[prior] == 19L), run$lengths[1] / 4))
      }
    }
    c(NA_real_, NA_real_)
  }
  kn <- as.data.frame(t(vapply(pairs, night, numeric(2))))
  names(kn) <- c("phone_min", "sleep_h")
  kn$pid <- k$pid[pairs]
  kn <- kn[complete.cases(kn), ]
  kn$phone <- kn$phone_min > 0
  kp <- aggregate(sleep_h ~ pid + phone, kn, mean)
  kisdi_tab <- data.frame(
    source = "KISDI 2025 diary (unweighted)",
    population = sprintf("Ages %d-%d", kisdi_age[1], kisdi_age[2]),
    people = length(unique(kn$pid)), nights = nrow(kn),
    pct_nights_screen_before_sleep = round(100 * mean(kn$phone), 1),
    sleep_h_with_screen = round(mean(kp$sleep_h[kp$phone]), 2),
    sleep_h_without_screen = round(mean(kp$sleep_h[!kp$phone]), 2))
}
class_ctx <- data.frame(
  source = "Class self-logs", population = "Our class (no age filter)",
  people = length(unique(nights$student_id)), nights = nrow(nights),
  pct_nights_screen_before_sleep = round(100 * mean(nights$group != "none"), 1),
  sleep_h_with_screen = round(mean(per_student$sleep[per_student$group != "none"]), 2),
  sleep_h_without_screen = round(mean(per_student$sleep[per_student$group == "none"]), 2))
context <- rbind(class_ctx, kisdi_tab)
cat("\nContext card (side by side, NOT merged):\n")
print(context, row.names = FALSE)
cat("Class: any screen in bed, self-reported hours of sleep.\n",
    "KISDI: smartphone as primary medium in the last awake hour, sleep bout from 15-min slots.\n",
    "Different people, dates and measures: read as context, not as a match.\n")
write.csv(context, "outputs/context_class_vs_kisdi.csv", row.names = FALSE)

writeLines(capture.output(sessionInfo()), "outputs/session_info.txt")
cat("\nDone. Charts and tables written to ./outputs\n")
