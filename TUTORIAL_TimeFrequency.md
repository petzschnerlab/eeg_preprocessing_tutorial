# Time-frequency tutorial, CPSY 1197

This is the third tutorial, for 1 December. [TUTORIAL.md](TUTORIAL.md) took you
from the raw recording to cleaned trials, and
[TUTORIAL_Averaging.md](TUTORIAL_Averaging.md) averaged them into ERPs and
tested the difference. Here you ask a different question of the same
recordings: not *how large is the average deflection*, but *which rhythms
change, when*.

**None of this goes in your paper.** The mini-paper is about the ERP and the
cluster test. This is here because the ERP throws away most of what the EEG
is doing, and you should see what that is before the course ends. You can run
all of it on your own data, and nothing you do here can damage what you
already submitted.

## Before you start

### 1. Have the files in the right place

The same folder you used for the preprocessing, with nothing moved:

```
your_folder/
  cpsy1197_timefreq_prepare.m
  cpsy1197_timefreq.m
  cpsy1197_timefreq_tutorial.m
  data/
    12/12_N400.set            <- the raw recording
    12/12_N400.fdt            <-   and its voltages
    12/12_N400_clean.mat      <- what your preprocessing produced
    ...one subfolder per participant you were assigned...
```

**You need all three files per recording**, and this catches people out:

| file | what it is used for |
|---|---|
| `.set` + `.fdt` | re-cutting the epochs from −1.2 to 1.5 s, which cannot be done from the clean file |
| `_clean.mat` | your bad channels, your ICA components, and which trials you kept |

If you deleted the raw files after submitting, copy them back. If you
deleted a `_clean.mat`, run `cpsy1197_preprocess` on that recording again —
and note that you will be making the bad-channel and ICA decisions afresh,
so your map may differ slightly from the one you would have had.

### 2. Put FieldTrip on the path

Exactly as before. In MATLAB, `cd` into your folder, then:

```matlab
addpath('/path/to/fieldtrip-20260812')
cpsy1197_check                          % must print READY
```

### 3. Run the three steps, in order

```matlab
cpsy1197_timefreq_tutorial              % the idea, on made-up signals. 15 min, no data
cpsy1197_timefreq_prepare('data')       % about 8 s per recording. Resumable.
ga = cpsy1197_timefreq('data')          % the grand average and six figures
```

The middle step is the only slow one. You can stop it with Ctrl+C and start
it again: anything already finished is skipped.

### 4. Nothing here can touch your paper

This was built so that it cannot damage the work you are being graded on.
The preprocessing is re-run, but with its saving switched off
(`params.save = false`), so it writes none of its usual output. Every file
this module creates has a name no other script uses:

| this module writes | your paper uses |
|---|---|
| `<id>_<exp>_tf.mat` | `<id>_<exp>_clean.mat`, `_summary.mat`, `_erp.mat` |
| `grandavg_tf_<exp>.mat` and `grandavg_tf_<exp>_*.png` | `grandavg_<exp>.mat` and `grandavg_<exp>_*.png` |
| `clusterstat_tf_<exp>.mat` | `clusterstat_<exp>_window.*`, `clusterstat_<exp>_full.*` |

Note the `_tf` in every name on the left. There is no overlap, so your
cleaned data, your summary files, your grand-average figures and your
cluster-test results all stay exactly as they are. If you want to be sure,
check the timestamps on them before and after.

---

There are three scripts and they do very different amounts of work:

```
nothing           ->  the idea, on made-up signals     (cpsy1197_timefreq_tutorial)
                      15 minutes, no data needed

raw + clean data  ->  one wide-epoch map per person    (cpsy1197_timefreq_prepare)
                      about 8 seconds per recording

those maps        ->  the grand average and 6 figures  (cpsy1197_timefreq)
                      under 20 seconds for everyone
```

Do them in that order. The middle one is the only slow step, and it is slow
because it reads every recording again from scratch.

---

## 0. Why the ERP is not enough

You have spent the term averaging. Averaging is a filter: it keeps whatever
happens at the same time **and the same phase** on every trial, and it
destroys everything else. That is the right thing to do if you want the P3b.
It is the wrong thing to do if you want to know what the brain's rhythms were
doing, because a rhythm that starts at a slightly different phase on each
trial averages to nothing at all.

Your lecture made this point with two pictures: an alpha burst and an evoked
potential. The evoked potential survives averaging. The alpha burst does not.
Everything below is about getting the alpha burst back.

**Question.** You have 100 trials. On every one of them, a clean 10 Hz
oscillation runs from 200 to 700 ms, with the same amplitude every time, but
starting at a random point in its cycle. What does the ERP show at 10 Hz?

> **Answer.** Almost nothing. With random starting phases the peaks of some
> trials land on the troughs of others and they cancel. With 100 trials the
> leftover is about 1/10 of a single trial's amplitude, which disappears into
> the rest of the ERP. The oscillation is in every trial and invisible in
> their average. This is not a measurement problem you can fix with more
> trials — more trials make it worse.

---

## 1. The idea, on made-up signals

```matlab
cpsy1197_timefreq_tutorial
```

No data, no FieldTrip, about 15 minutes. It shows a figure, explains it, asks
you something, and waits for Enter. Everything in it is simulated on purpose:
when you make the signal yourself you know the right answer, so you can tell
whether the method found it.

The eight steps are below, with the point of each. If you are reading this to
follow along in class rather than running it, the figures are the ones on the
screen.

### 1.1 The spectrum says *which* frequencies, not *when*

Two signals. Both contain half a second of 6 Hz and half a second of 15 Hz.
In one the 6 Hz comes first, in the other it comes second. Their power
spectra are **identical**.

This is not a flaw in the Fourier transform, it is what the Fourier transform
is. It asks how much of each frequency is in the whole stretch, and that
question has nowhere to put the word "when". Everything that distinguishes
the two signals has been thrown away.

### 1.2 A window gives it a time axis

The fix is the obvious one, and it is the one your lecture showed as a grid
of little clock faces: do not transform the whole stretch at once. Take a
short window, transform what is inside it, slide it along, repeat. One
spectrum per position is a **map** — time across, frequency up, power as
colour.

Each window is multiplied by a taper first, for the reason you already know.
A window cut with scissors has two sharp edges, and a sharp edge puts energy
at every frequency at once (the Gibbs ripple). The taper fades the window in
and out so there is no edge left to ripple.

### 1.3 Uncertainty: you cannot have both resolutions

The same signal, with windows of 0.1 s, 0.4 s and 1.2 s.

**Question.** Before you look: the short window should make the two bursts
easier to separate in *time*. What does it do to frequency?

> **Answer.** It smears it. A window of T seconds cannot distinguish
> frequencies closer together than about 1/T hertz. A 0.5 s window gives you
> about 2 Hz, which is usable. A 0.1 s window gives you about 10 Hz, which is
> wider than the entire alpha band — useless. The long window is the mirror
> image: beautiful frequency resolution, no idea when anything happened.
>
> This is the **time-frequency uncertainty principle**. It is not a
> limitation of the software or of your computer. To measure a frequency you
> have to watch for a while, and whatever happened during that while gets
> blurred together. Your lecture already named the cost when it introduced
> tapering: *the cost is a loss in resolution*. This is the same cost, stated
> as a law. The only choice you have is where to spend the blur.

### 1.4 The Morlet wavelet: a sinusoid inside a Gaussian

Here is the idea that spends the blur intelligently.

In step 1.2 every window was the same length, so a 4 Hz wave and a 25 Hz wave
were measured over the same stretch of time. But that is a strange thing to
do. One cycle of 4 Hz already takes a quarter of a second; 25 Hz fits
twenty-five cycles into one second. A window that is generous for 25 Hz is
far too short for 4 Hz, and a window that suits 4 Hz wastes all the timing
information 25 Hz could have given you.

So let the window length **follow the frequency**: always the same number of
cycles, never the same number of seconds.

That is a wavelet. Take a sinusoid at the frequency you want, multiply it by
a Gaussian bell, and you have a short burst of that frequency and nothing
else. Slide it along the signal and ask at each point how well it matches.
Where the signal contains that rhythm, the match is large.

```
     wavelet  =  sinusoid at f   ×   Gaussian bell
```

Why a Gaussian and not some other bell? Because the Gaussian is the one shape
that is as compact as the uncertainty principle allows in time and in
frequency at the same time. Any other bell is worse at one or the other.
This is also why it is the shape of the taper you already met.

The one number you choose is **width**: how many cycles fit inside the bell.
We use 5.

| | width 5 at 4 Hz | width 5 at 25 Hz | width 10 at 4 Hz |
|---|---|---|---|
| Gaussian sd = width / (2π·f) | 0.199 s | 0.032 s | 0.398 s |
| reaches ±3 sd | ±0.60 s | ±0.10 s | ±1.19 s |
| frequency resolution | about 1.6 Hz | about 10 Hz | about 0.8 Hz |

**Question.** Read the table. A low width and a high width are each good for
something. Which would you use to catch a brief gamma burst, and which to
measure the exact frequency of someone's alpha peak?

> **Answer.** Low width for the burst: a short wavelet, sharp in time. High
> width for the alpha peak: a long wavelet, sharp in frequency. Width 5 is a
> compromise that works across 4 to 25 Hz, which is why it is the default
> here. It is a choice, not a fact, and like `clusteralpha` it is the kind of
> choice you report.

### 1.5 Edges, and why we cut the epochs wider than we plot

This is the step that explains the whole prepare script, so it is worth
getting straight.

To put a number at time 0 and 4 Hz, the wavelet has to lie on top of the data
from −0.6 s to +0.6 s. If your epoch does not reach that far, the software
fills the gap with made-up values and the number you get is partly about the
filling. The region where this happens is the **cone of influence**: widest
at the lowest frequency, because that is where the wavelet is longest.

The figure shows a 10 Hz burst analysed twice: once from a −0.2 to 0.8 s
epoch, once from a −1.2 to 1.5 s epoch cropped to the same window. The dashed
lines are the cone.

**Question.** Look at where the two dashed lines cross, at about 5 Hz. What
does that crossing mean?

> **Answer.** Below that frequency, *every* time point in the one-second
> epoch is inside the cone — including the middle. A one-second epoch cannot
> give you an honest 4 Hz estimate anywhere, not at the edges and not at
> t = 0. There is simply not enough data on either side of any point.

That is why `cpsy1197_timefreq_prepare` reads your recordings again and cuts
epochs from **−1.2 to 1.5 s**, and then only ever plots −0.5 to 0.8 s. The
extra second at each end is never shown to anyone. It exists to be eaten by
the wavelets. The arithmetic:

```
lowest frequency           4 Hz
Gaussian sd                5 / (2π × 4)   = 0.199 s
wavelet reaches            3 × 0.199      = 0.597 s either side
earliest point plotted     -0.5 s         needs data from -1.097 s   (we have -1.2)
latest point plotted       +0.8 s         needs data to   +1.397 s   (we have +1.5)
```

The prepare script checks this for you and refuses to run with settings that
do not add up.

### 1.6 1/f, and why every map is divided by a baseline

EEG power is not spread evenly over frequencies. There is far more power at
4 Hz than at 25 Hz, at every moment, in every condition, in every person,
with a bump where the alpha rhythm sits. That background is enormous compared
with anything a stimulus does.

So every value is divided by the average power at the **same channel and the
same frequency** during the baseline, and the result is put in decibels:

```
dB  =  10 × log10( power / baseline power )
```

Now 0 means "the same as before the stimulus" and every frequency is on one
readable scale.

| dB | means |
|---|---|
| +3 | about twice the power |
| +1 | about 26% more |
| 0 | unchanged |
| −1 | about 21% less |
| −3 | about half |

Two words you will need: a **drop** is event-related desynchronisation
(**ERD**), a **rise** is event-related synchronisation (**ERS**). The names
come from the idea that a population of neurons oscillating together produces
a large scalp rhythm, and that the rhythm shrinks when they stop doing the
same thing at the same time. Treat the names as labels for "less power" and
"more power" — the mechanism behind them is still argued about.

Two choices in how we do it, both deliberate:

- **The baseline is pooled over the two conditions, not taken separately for
  each.** Targets and standards are interleaved in the same block, so before
  the stimulus appears nothing distinguishes them. Any difference there is
  noise, and giving each condition its own baseline would push that noise
  into the result.
- **It is done per participant, before averaging.** The raw scale differs
  enormously from head to head, mostly for reasons about skulls rather than
  brains.

### 1.7 Evoked, induced, total

Sixty simulated trials. Each contains two things: a bump at 0.3 s that is
**identical on every trial**, like an ERP, and a 10 Hz burst at the same time
on every trial but at a **random starting phase**, like a real alpha
response. Three maps are computed from them.

| | how | what it contains |
|---|---|---|
| **total** | power of each trial, then average the powers | everything |
| **evoked** | average the trials first, then take the power of the average | only what is phase-locked |
| **induced** | subtract the average from each trial, then total power | everything that is not phase-locked |

**Question.** The 10 Hz burst is present on every single trial. Which of the
three maps show it: all three, total and evoked, or total and induced?

> **Answer.** Total and induced. The burst starts at a random phase, so
> across trials its peaks land on other trials' troughs and the average
> cancels them. The evoked map, which is built from that average, has almost
> no 10 Hz in it. The bump, identical every time, survives averaging
> perfectly and dominates the evoked map. Taking the average out of every
> trial leaves the burst untouched, which is the induced map.

This is exactly the thing an ERP cannot do, and the reason this tutorial
exists. **An ERP is the evoked part and nothing else.**

One warning about `induced`: subtracting an average estimated from *n* trials
also removes about 1/n of each trial's noise, so a condition with 35 trials
and a condition with 155 trials are not treated equally. That is one of the
reasons the prepare script makes the trial counts equal before it computes
anything.

---

## 2. Preparing your own data

```matlab
cpsy1197_timefreq_prepare('data')
```

For every `*_clean.mat` it finds, it re-reads the raw recording and runs the
whole pipeline again with epochs of −1.2 to 1.5 s.

**You make no new decisions.** Your bad channels, your ICA components and
your kept trials are read out of the files you already have. Specifically:

| what | where it comes from |
|---|---|
| bad channels | `log.badChannels` in your clean file |
| ICA components removed | `log.icaRemoved` |
| which trials you kept | matched by the **sample of each trial's event**, not by its number |
| the peak-to-peak rule | switched off — it already ran, in your run |

The trial matching deserves a note. Trials are matched by *when their event
happened in the recording*, not by their position in the list. If a wider
epoch runs off the end of the recording, that trial is dropped and every
later trial shifts by one — so matching by number would silently pair up the
wrong trials. Matching by event sample cannot do that. The script tells you
if any trial was lost this way.

### The three experiments are not identical

Most of this module is the same whichever recording you did, but three
things differ and it is worth knowing which.

| | P3b | N170 | N400 |
|---|---|---|---|
| contrast | target − standard | faces − cars | unrelated − related |
| channel (default) | Pz | PO8 | CPz |
| trials per condition, roughly | 35 and 155 | 70 and 70 | 50 and 50 |
| nearest earlier stimulus | 1.4 s before | 1.4 s before | **1.1 to 1.2 s before** (the prime) |

**The N170 recording has four conditions, not two.** As well as faces and
cars it contains scrambled faces and scrambled cars. Nothing in this course
compares those, and ERP CORE's N170 is faces minus cars, so the prepare
script computes only the two conditions of the contrast. The scrambled
trials are in your data and are simply not used.

**The N400 baseline sits closer to the previous stimulus than the others
do.** The trials are the *target* words, and the prime word comes 1.1 to
1.2 s earlier. The baseline itself, −0.5 to −0.2 s, is comfortably clear of
it. But remember the cone of influence: a 4 Hz wavelet placed at −0.5 s
reaches back to −1.10 s, which just touches the prime. So at the very lowest
frequencies the earliest part of the N400 map, and a little of its baseline,
contains some of the brain's response to the prime.

That is worth knowing and it is not a disaster, for one reason: the prime is
a word in both conditions, and whether the pair is related or unrelated
cannot be known until the target appears. Whatever the prime does, it does
equally in both conditions, so it cancels in the difference. If you ever
wanted to report absolute N400 power at 4 Hz early in the epoch, you would
have to deal with it. For the contrast, you do not.

**Question.** Why does this problem not arise for the P3b and the N170?

> **Answer.** Their stimuli are 1.4 to 1.5 s apart rather than 1.1, and more
> importantly every stimulus in those experiments *is* a trial. In the N400
> the primes are extra stimuli sitting between the trials, so the nearest
> preceding event is much closer than the nearest preceding trial.

### Will the ICA find the same components again?

Yes, and this is not luck. The ICA runs on the **continuous** recording, at
stage 5, before any epoching happens at stage 8. Widening the epochs changes
nothing that happens before stage 8. The random seed is fixed at 42, so the
decomposition is identical and component 3 is still the component you looked
at and judged.

This was checked rather than assumed: a recording re-run from its saved log
produced averages matching the original file to within 5 × 10⁻⁷ µV, which is
single-precision rounding on values of about 10 µV.

### It will not touch your submitted files

The script passes `params.save = false` to the pipeline, which is a switch
added for exactly this purpose. Your `_clean.mat` and `_summary.mat` are not
rewritten, not even with identical content. The only new file is
`<id>_<exp>_tf.mat`, about 0.9 MB per recording.

### What it prints

```
=== CPSY 1197 time-frequency, preparing ===
7 recording(s)
Wide epoch -1.2 to 1.5 s; wavelets 5 cycles, 4 to 25 Hz, estimated -0.5 to 0.8 s.
Trial counts of the two conditions are made equal (seed 42).

1_P3                         P3b, target 35, standard 35  ->  1_P3_tf.mat (0.9 MB, 14 s)
2_P3                         P3b, target 38, standard 38  ->  2_P3_tf.mat (0.9 MB, 8 s)
...
```

Seven P3b recordings took 56 seconds in total, so reckon on about 5 minutes
for a whole experiment of 35 and about 15 for all 110. The first recording is
always slower than the rest. A recording that already has a `_tf.mat` is
skipped, so you can stop it and start it again, and running it twice costs
nothing.

**Question.** The P3b has about 35 targets and 155 standards, and the script
throws away 120 standards to make the counts equal. Why is that better than
keeping them?

> **Answer.** Power is a squared quantity, and its estimate from a small
> number of trials is noisier than from a large number. Noise does not
> average to zero in a power estimate the way it does in an ERP — it adds a
> positive offset. So the condition with fewer trials would come out looking
> systematically different from the condition with more, in every
> participant, in the same direction, with no brain involved at all. Equal
> counts remove the problem at the cost of some precision. The subsample uses
> seed 42, so everyone in the class gets the same one.

---

## 3. The result, figure by figure

```matlab
ga = cpsy1197_timefreq('data');
```

A few seconds. All the slow work happened in step 2. It prints:

```
=== CPSY 1197 time-frequency across participants: P3b ===
  7 participants: [1 2 3 4 5 7 8]
  channel Pz, baseline -0.5 to -0.2 s, pooled over both conditions

Power change at Pz, 200 to 600 ms, relative to baseline (dB).
Mean over 7 participants, standard error in brackets:

  band               target         standard       difference
  theta            0.66 (0.66)      0.05 (0.59)      0.61 (0.33)
  alpha           -3.83 (0.82)     -2.64 (0.58)     -1.19 (0.53)
  beta            -2.70 (0.28)     -2.04 (0.21)     -0.65 (0.21)
```

(Those are seven participants as a first look. Your numbers will differ, and
with the full set the standard errors will shrink.)

Six figures are written next to the data as `grandavg_tf_<experiment>_*.png`.

> **A note before you look.** Your lecture slide on absolute versus baseline
> ERSP came from EEGLAB, which draws frequency **increasing downward**.
> FieldTrip and these figures draw it **increasing upward**, the usual way
> round for a graph. The pictures are the same; one of them is upside down
> relative to the other.
>
> EEGLAB also calls this an ERSP, event-related spectral perturbation.
> FieldTrip calls it a TFR, a time-frequency representation. Same thing.

### Figure 1 — `_channel`: the result

Three maps at one channel: each condition against its baseline, and their
difference. Time across, frequency up, colour is dB. Red is more power than
baseline, blue is less, white is no change.

For the P3b at Pz there are **two effects in opposite directions**:

- a **red band at 4 to 7 Hz** from about 100 to 500 ms — theta synchronisation,
  larger for targets
- a **blue region from 8 to 25 Hz** from about 200 ms onwards — alpha and beta
  desynchronisation, also larger for targets

**Question.** The theta increase peaks at around 250 ms. What else that you
have measured in this course peaks at about that latency, at this same
channel, for targets and not standards?

> **Answer.** The P3b. This is not a coincidence, and figure 3 will show why:
> a large, slow, time-locked deflection *is* low-frequency power. Part of
> what you are seeing in the theta band is the P3b, viewed in a different
> coordinate system.

**Question.** Look at the difference map before time zero. It is not flat —
there are patches of colour. Should it be flat?

> **Answer.** No, and it would be suspicious if it were. The baseline is
> pooled over the conditions, so it forces the two of them to average to
> zero *together*; their difference is left free, before the stimulus as
> much as after it.
>
> Some of what you see there is noise, and it is a useful calibration: a
> blob after zero that is no stronger than the blobs before zero is not a
> finding. But not all of it is noise. On the full class set the pre-stimulus
> difference is statistically significant for two of the three experiments,
> for a reason worth understanding. See "The control that should worry you"
> below.

### What your experiment shows

All three experiments give a significant difference. The numbers below are
the whole class set, at each experiment's ERP channel, 200 to 600 ms.

| | N | theta | alpha | beta | cluster test |
|---|---|---|---|---|---|
| **P3b** target − standard | 33 | **+0.35** (0.15) | **−0.99** (0.19) | **−0.38** (0.10) | p ≤ 0.0004 |
| **N170** faces − cars | 37 | −0.09 (0.13) | +0.20 (0.10) | **+0.25** (0.06) | p ≤ 0.0004 |
| **N400** unrelated − related | 36 | −0.03 (0.12) | **+0.27** (0.10) | −0.15 (0.09) | p = 0.0016 |

Standard errors in brackets, all in dB.

Two things are worth noticing before you read anything into them.

**The band numbers and the cluster test do not have to agree, and here they
often do not.** The N170's alpha difference at PO8 is +0.20 dB with a
standard error of 0.10 — on its own, unremarkable. The cluster test still
returns p ≤ 0.0004, because it looks at all thirty channels and twenty-two
frequencies at once and finds the same small difference almost everywhere. A
small effect that is everywhere beats a large effect in one place. Neither
number is wrong; they answer different questions.

**The P3b is the only one where the effect is large at the single channel
you already know.** Its alpha difference is −0.99 dB with t = −5.3 at Pz.
The other two are small there. So if you ran the N170 or the N400, expect
the map at your ERP channel to look modest, and expect the statistics to
disagree with your eyes.

**Every recording also shows one large effect that has nothing to do with
the contrast**: alpha and beta power drop by 2 to 5 dB after any visual
stimulus, in both conditions, in nearly every participant. That is the
visual system responding to something appearing on a screen. It is the
biggest thing on the map and it is not an answer to anyone's question.

### The control that should worry you, and why it mostly should not

When you run with `stats`, the test is run **twice**: once after the
stimulus and once on the pre-stimulus baseline as a control. The second one
exists because of a question worth asking — if the conditions differ before
the stimulus appears, the stimulus cannot be the reason.

People often assume the baseline makes this impossible. It does not. The
baseline divides both conditions by the *same* number, so together they
average to 0 dB there; their *difference* is left completely free.

On the class set the control comes back:

| | control, pre-stimulus | real test, post-stimulus |
|---|---|---|
| P3b | p = 0.0076 | p ≤ 0.0004 |
| N170 | p = 0.38 | p ≤ 0.0004 |
| N400 | p = 0.0004 | p = 0.0016 |

For the P3b and the N400 there is a real, statistically detectable
difference between the conditions **before the stimulus arrives**.

Where does it come from? Almost certainly the previous trial. Stimuli are
about 1.4 s apart, and you can see on your own figure 1 that the alpha drop
has still not finished at 801 ms, the last point plotted. So every trial's
baseline contains the tail of the trial before it — and in an oddball, what
precedes a target is not what precedes a standard.

**Is the real effect therefore worthless? No, and here is how to check.**
Compare the sizes and the signs at your channel:

| P3b, alpha at Pz | before the stimulus | after |
|---|---|---|
| difference | +0.28 dB (t = 1.6) | **−0.99 dB (t = −5.3)** |

The post-stimulus effect is three times larger and points the *other way*.
Whatever is going on before the stimulus, it cannot be what produces the
effect after it. For the N400 the pre-stimulus and post-stimulus alpha
differences have the same sign, and the post-stimulus one is only twice as
large, so there you should be more careful.

**Question.** The cluster test found nothing in the N170's pre-stimulus
window (p = 0.38) but a great deal after it. Why does that make the N170
result easier to interpret than the N400's?

> **Answer.** Because the N170 conditions are indistinguishable until the
> picture appears, so anything that separates them afterwards must have been
> caused by the picture. In the N400 the conditions already differ slightly
> beforehand, so part of what the test finds afterwards might be a
> continuation of that rather than a response to the target word. It does
> not make the N400 result wrong, it makes it harder to attribute.

This is the single most useful habit in this whole tutorial: **run your test
on a window where the answer must be "nothing", and see whether it agrees.**
If it does not, you have learned something about your data that no amount of
staring at the real result would have told you.

### Figure 2 — `_absolute`: why the baseline step exists

The same data twice: raw power on the left, dB against baseline on the right.

On the left you see a bright horizontal band at about 10 Hz and a general
fall-off towards high frequencies — the alpha rhythm sitting on the 1/f
background. You cannot see the stimulus at all. On the right the same data
show a clear event.

Nothing was added between the two panels. The entire difference is dividing
by a number that does not depend on time.

**Question.** The alpha band is the brightest thing in the left panel and
shows the largest *drop* in the right panel. Is that a coincidence?

> **Answer.** No, but it is worth being careful. Alpha is where the most
> power is, so it has the most room to fall; a band with almost no power
> cannot show a large decrease. This is a real reason to be suspicious of raw
> differences and a real reason to use a ratio measure like dB, which asks
> "what fraction of its own baseline did this change by" rather than "how
> many µV² did this change by".

### Figure 3 — `_evokedinduced`: what the ERP kept and what it threw away

Total, evoked and induced for the first condition, each against its own
baseline. **Each panel has its own colour scale** — evoked power changes by
far more than total power does, and one shared scale would flatten the other
two.

What you should see for the P3b at Pz:

- **total**: theta up, alpha and beta down
- **evoked**: a strong low-frequency increase and essentially nothing above
  8 Hz
- **induced**: the alpha and beta decrease, with a much smaller theta rise

**Question.** The evoked map is nearly empty above 8 Hz. What does that tell
you about the alpha decrease?

> **Answer.** That it is not phase-locked to the stimulus. The alpha change
> happens at a reliable *time* after the stimulus but at an unreliable
> *phase*, so it vanishes from the average. It is in every trial and absent
> from the ERP. Everything you learn from the alpha effect is something your
> ERP analysis could not have told you.

**Question.** And what does the strong low-frequency blob in the evoked map
tell you about the theta increase?

> **Answer.** That a good part of it is the ERP. Compare the theta rise in
> the total map with the smaller one in the induced map: the difference
> between them is the P3b's contribution. So "theta synchronisation" here is
> partly a genuine change in rhythm and partly the slow deflection you
> already measured, wearing a different hat. Separating them properly is a
> research question, not a tutorial question, but you should know the
> ambiguity is there before you write a sentence about theta.

### Figure 4 — `_bands`: the same thing, easier to read

Theta (4–7 Hz), alpha (8–12 Hz) and beta (13–25 Hz) averaged within their
bands and drawn over time, both conditions, shaded by one standard error
across participants. The band names are the ones from your lecture.

A map is good for finding an effect and bad for judging its size. This figure
is the opposite. Use it to read off *when* things happen and whether the two
conditions are really separated or only look it in colour.

### Figure 5 — `_topography`: where on the head

The alpha change, 8–12 Hz over 200–600 ms, drawn on the scalp for each
condition and the difference. For a visual task the alpha drop should be
clearly posterior.

**Question.** The P3b itself is a positivity that is also largest at parietal
sites. Does a posterior alpha effect at the same place mean they are the same
thing?

> **Answer.** No. Two effects can share a scalp distribution and have nothing
> to do with each other — scalp topography is a weak constraint, because
> everything is blurred by the skull. Figure 3 is the stronger argument here:
> the alpha effect is not phase-locked, the P3b is, so they cannot be the
> same signal whatever their topographies look like.

### Figure 6 — `_individual`: is the average real?

Every participant's difference map at the chosen channel, same colour scale.
This figure answers the question from Quiz 5: a grand average is an average,
and averages hide their composition. If two people have enormous effects and
the rest have none, you see it here and nowhere else.

The script also prints anyone more than 2.5 SD from the group mean, the same
rule `cpsy1197_average_across` uses, **and one check that rule cannot do.**

A participant with very few trials does not usually have an extreme *mean* —
their whole map is just noisier, everywhere, in both directions. Averaged
with everyone else that adds variance without adding signal, and a 2.5 SD
rule on a single number will never notice. So the script also measures the
spread of each participant's difference map and names anyone whose map is
more than 1.5 times as variable as the group's median. Those participants
are labelled "(noisy)" in red in figure 6.

This is also why `minTrials` is **20** here and only 10 in
`cpsy1197_average_across`. Power is a squared quantity and its noise falls
off as 1/√n, so a map from 12 trials is about twice as noisy as one from 50.
(In this dataset one N400 participant kept 12 trials per condition; including
them tripled the group's alpha difference, from 0.14 dB to 0.48, and more
than tripled its standard error. An ERP from 12 trials is merely weak. A
power map from 12 trials is actively misleading.)

---

## 4. Testing it properly

Everything above is description. A blob of colour is not a result until
something has told you how often a blob that size turns up by chance.

The good news is that you already know the test. The cluster-based
permutation test from [TUTORIAL_Averaging.md](TUTORIAL_Averaging.md) does not
care how many dimensions the data have. For the ERP it clustered over
**channels × time**. For a time-frequency map it clusters over
**channels × frequency × time**: neighbouring points that pass the threshold
join into a blob, each blob gets the sum of its *t*-values, and the largest
blob is compared against the largest blob from each of many condition swaps.

Two things change, and both make the test harder:

- **There are more points.** Searching 0 to 0.8 s, 30 channels × 22
  frequencies × 40 times is 26,400 tests, against 7,680 for the ERP version.
  The cluster test handles this correctly — that is its whole point — but a
  real effect has to be larger to stand out against the bigger search.
- **Neighbouring points are much more alike.** A wavelet at 10 Hz reaches
  about 0.24 s either side of where it sits, so two values 50 ms apart are
  built from almost the same stretch of data and are nowhere near
  independent. This does not break the test. It does mean clusters come out
  smooth and large, so their extent should be described loosely.

The same warning from the ERP test applies, doubled: **the cluster test tells
you the two conditions differ somewhere, not where**. With a cluster running
from 8 to 20 Hz and 200 to 700 ms you may report that the conditions differ.
You may not report that the effect is in the alpha band and not the beta
band, nor that it starts at 200 ms.

If you want to make a claim about a specific band and window, choose them
before you look, measure one number per participant in them, and do a
*t*-test. `ga.bands.alpha` in the output of `cpsy1197_timefreq` is exactly
that: one row per participant, three columns (first condition, second
condition, their difference).

To run the test:

```matlab
ga = cpsy1197_timefreq('data', struct('stats', true));
```

It is off by default because it takes a minute or two. The settings
(`clusteralpha`, `alpha`, `minnbchan`, `seed`) are the same as in
`cpsy1197_cluster_test` and mean the same things. With seven P3b
participants it prints:

```
=== Cluster test over channels x frequency x time: P3b ===
  target minus standard, 7 participants
  30 channels x 22 frequencies x 40 time points = 26400 points
  every possible swap (128), so the p-value is exact

  negative cluster: summed t  -6616.0,  p <= 0.0156, the smallest this test can return
      379 to 762 ms,  7 to 25 Hz,  30 channel(s): Fp1 F3 F7 ...
```

Note what that cluster is: 30 channels out of 30, 7 to 25 Hz, most of the
epoch. A cluster that large is a perfectly good answer to "do the conditions
differ at all" and tells you nothing whatever about where or when. That is
the test working as designed, not a disappointment.

---

## 5. The settings, and what they do

| setting | value | what happens if you change it |
|---|---|---|
| `width` | 5 cycles | lower: sharper in time, blurrier in frequency. Higher: the reverse, and the cone of influence grows, so the epoch must grow too. |
| `foi` | 4 to 25 Hz | below 4 Hz the wavelets get too long for the epoch, and 30 Hz is where the low-pass filter from preprocessing starts removing things. |
| `toi` | −0.5 to 0.8 s, every 20 ms | a finer step does not add information, only file size: neighbouring points already overlap. |
| epoch | −1.2 to 1.5 s | the smallest window that keeps the whole plotted range out of the cone of influence at 4 Hz. |
| baseline | −0.5 to −0.2 s | ends at −0.2 s rather than 0 s because a wavelet sitting at −0.1 s already overlaps the stimulus; a baseline touching zero would contain part of the response. |
| `matchTrials` | true | false keeps all trials and reintroduces the trial-count bias described in section 2. |
| `minTrials` | 20 | higher than the ERP's 10, on purpose: see figure 6 above. |

To look somewhere else, pass a channel:

```matlab
cpsy1197_timefreq('data', struct('channel', 'Oz'))
cpsy1197_timefreq('data', struct('channel', 'Oz', 'band', [4 7], 'window', [0.1 0.5]))
```

The default channel is the one your ERP used (Pz, PO8 or CPz). That makes the
two analyses comparable, but it is not necessarily where the rhythm effects
are largest — posterior channels usually show alpha best.

---

## 6. If something breaks

**`No *_tf.mat found under data`** — run `cpsy1197_timefreq_prepare('data')`
first.

**`no <id>_<exp>.set next to the clean file`** — the prepare step needs the
raw recording, not only the cleaned one, because it re-epochs from scratch.
Copy the `.set` and `.fdt` back next to the clean file.

**`this clean file has no sampleinfo`** — it was written by an older version
of the pipeline. Run the preprocessing again for that recording.

**`The epoch -1.2 to 1.5 s is too short`** — you lowered `foi` or raised
`width`, and the wavelets no longer fit. The message tells you the range you
now need. Widen `prestim` and `poststim` to match.

**Some trials were "lost to the wider epoch"** — a trial sat near the start or
end of the recording and the wider epoch ran off the edge. A handful is
normal and harmless. If you lose many, the recording probably started
recording very close to the first stimulus.

**`this recording has no trials left at all`** — the preprocessing run that
made that `_clean.mat` rejected every trial, so there is nothing to analyse.
Two of the 110 recordings in the class set are like this. Check the report
for that run; a 100% rejection almost always means every trial was marked by
hand during the visual check.

**It is slow** — nearly all the time is the ICA, which is recomputed because
the pipeline does not save the unmixing matrix. Run it once and leave it; the
results are cached in the `_tf.mat` files and `cpsy1197_timefreq` is fast.

**The figures look flipped compared with the lecture slides** — they are. See
the note at the start of section 3.
