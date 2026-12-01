function cpsy1197_timefreq_tutorial(params)
% CPSY1197_TIMEFREQ_TUTORIAL  A guided tour through time-frequency analysis.
%
%   cpsy1197_timefreq_tutorial
%   cpsy1197_timefreq_tutorial(struct('wait', false))
%
% You already know the Fourier transform: any stretch of signal can be
% written as a sum of sinusoids, and the power spectrum says how much of
% each one there is. This tour starts from that and builds up to a
% time-frequency map, one step at a time. It shows a figure, explains it,
% sometimes asks you a question, and waits for Enter.
%
% Everything here is made up, on purpose. When you simulate the signal you
% know the right answer, so you can tell whether the method found it. The
% last step points at your own data.
%
% The steps
%   1. The spectrum says which frequencies, not when
%   2. Cut the signal into windows, and the spectrum gets a time axis
%   3. Short window or long window: you cannot have both resolutions
%   4. The Morlet wavelet: a sinusoid inside a Gaussian
%   5. Edges: why we re-cut the epochs wider than we plot
%   6. 1/f, and why every map is divided by a baseline
%   7. Evoked, induced, total: what survives averaging and what does not
%   8. Your own data
%
% About 15 minutes. Ctrl+C stops it. No data and no FieldTrip needed for
% steps 1 to 7.
%
% params (all optional)
%   wait      false: run through without stopping. Default true (false with -batch).
%   figures   a folder: save each step's figure there as a .png. Default: none.
%   seed      start of the random numbers. Default 42.
%   where     your data folder, for step 8. Default 'data'.
%
% See also CPSY1197_TIMEFREQ, CPSY1197_TIMEFREQ_PREPARE

if nargin < 1, params = struct(); end
p.wait    = ft_getoptlocal(params, 'wait',    ~batchStartupOptionUsed);
p.figures = ft_getoptlocal(params, 'figures', '');
p.seed    = ft_getoptlocal(params, 'seed',    42);
p.where   = ft_getoptlocal(params, 'where',   'data');
if ~isempty(p.figures) && ~isfolder(p.figures), mkdir(p.figures); end
rngBefore  = rng;
rngRestore = onCleanup(@() rng(rngBefore)); %#ok<NASGU>
rng(p.seed, 'twister');

fs = 256;                       % Hz, the rate of your own data after downsampling
t  = -1.2 : 1/fs : 1.5;         % s, the wide epoch of the prepare step
col = [0.00 0.45 0.74; 0.85 0.33 0.10; 0.15 0.15 0.15];

fprintf(['\n==================================================================\n' ...
         '  CPSY 1197  Time-frequency analysis, a guided tour\n' ...
         '==================================================================\n']);

%% ============================================= 1. WHICH, BUT NOT WHEN
header(1, 'The spectrum says which frequencies, not when');
para(['Here are two signals. Both are made of exactly the same two ingredients: ' ...
      'a 6 Hz wave and a 15 Hz wave, each lasting about a quarter of a second. ' ...
      'In signal A the ' ...
      '6 Hz comes first. In signal B the 15 Hz comes first. Everything else is the same.']);

% The two bursts sit symmetrically about the middle of the epoch. That matters:
% spectrum1 tapers the whole epoch before transforming it, and a taper peaks in
% the middle, so a burst placed off-centre would be weighted down. Symmetric
% placement makes B the time-reverse of A, which is what guarantees that the two
% spectra below come out identical rather than merely similar.
tc  = (t(1) + t(end)) / 2;      % middle of the epoch, here 0.15 s
sep = 0.375;                    % each burst this far from it
A = burst(t, 6,  tc-sep, 0.25) + burst(t, 15, tc+sep, 0.25);
B = burst(t, 15, tc-sep, 0.25) + burst(t, 6,  tc+sep, 0.25);

f1 = figure('Name', 'Step 1', 'Color', 'w', 'Position', [80 80 900 560]);
tiledlayout(f1, 2, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
for k = 1:2
    x = {A, B}; nm = {'A', 'B'};
    ax = nexttile(k); plot(ax, t, x{k}, 'Color', col(k,:), 'LineWidth', 1);
    nice(ax, 'time (s)', 'amplitude'); xlim(ax, [-1 1.3]);
    title(ax, sprintf('signal %s', nm{k}), 'FontWeight', 'normal');
end
for k = 1:2
    x = {A, B};
    [fr, pw] = spectrum1(x{k}, fs);
    ax = nexttile(2+k); plot(ax, fr, pw, 'Color', col(k,:), 'LineWidth', 1.4);
    nice(ax, 'frequency (Hz)', 'power'); xlim(ax, [0 30]);
    title(ax, 'its power spectrum', 'FontWeight', 'normal');
end
savefig_(p, 1, f1);

g = askletter(p, ['  QUESTION. Look at the two spectra. Which is true?' newline ...
    '    a) A has more 6 Hz than B' newline ...
    '    b) B has more 15 Hz than A' newline ...
    '    c) the two spectra are the same' newline '  > '], 3);
if ~isempty(g), fprintf('  You said %c. ', 'a'+g-1); else, fprintf('  '); end
para(['c. The spectra are the same, because the ingredients are the same. The ' ...
      'Fourier transform asks how much of each frequency is in the whole stretch, ' ...
      'and that question has no place to put the word "when". Everything that ' ...
      'tells A from B has been thrown away. This is the problem the rest of the ' ...
      'tour solves.']);
goon(p);

%% ============================================= 2. GIVE IT A TIME AXIS
header(2, 'Cut the signal into windows, and the spectrum gets a time axis');
para(['The fix is the obvious one: do not transform the whole stretch at once. ' ...
      'Take a short window, transform what is inside it, slide it along, and ' ...
      'repeat. Each window gives one spectrum, and a spectrum per time point is ' ...
      'a map: time across, frequency up, power as colour. That is a ' ...
      'time-frequency map, and it is the same picture the lecture slide showed ' ...
      'as a grid of little clock faces.']);
para(['Every window is multiplied by a taper before it is transformed, for the ' ...
      'reason you already know: a window cut with scissors has two sharp edges, ' ...
      'and sharp edges put energy at every frequency (the Gibbs ripple). A taper ' ...
      'fades the window in and out so there are no edges left.']);

f2 = figure('Name', 'Step 2', 'Color', 'w', 'Position', [80 80 980 560]);
tiledlayout(f2, 2, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
ax = nexttile([1 2]); plot(ax, t, A, 'Color', col(1,:), 'LineWidth', 1);
nice(ax, '', 'amplitude'); xlim(ax, [-1 1.3]);
title(ax, 'signal A again: 6 Hz first, then 15 Hz', 'FontWeight', 'normal');
[M, tt, ff] = stft(A, fs, t, 0.5);
ax = nexttile; tfshow(ax, tt, ff, M); nice(ax, 'time (s)', 'frequency (Hz)');
title(ax, 'its map, window 0.5 s', 'FontWeight', 'normal');
[M2, tt2, ff2] = stft(B, fs, t, 0.5);
ax = nexttile; tfshow(ax, tt2, ff2, M2); nice(ax, 'time (s)', '');
title(ax, 'signal B, the same window', 'FontWeight', 'normal');
savefig_(p, 2, f2);
para(['Now A and B are obviously different, and the map says what the spectrum ' ...
      'could not: 6 Hz early and 15 Hz late, or the other way round.']);
goon(p);

%% ============================================= 3. UNCERTAINTY
header(3, 'Short window or long window: you cannot have both resolutions');
g = asknumber(p, ['  QUESTION, before you look. The window above was 0.5 s long. ' ...
    'Suppose we shorten it to 0.1 s. Will the two bursts be easier or harder to ' ...
    'separate in TIME? Type 1 for easier, 2 for harder.']);
if ~isempty(g)
    if g == 1, fprintf('  You said easier. Correct.\n'); else, fprintf('  You said harder. Have a look.\n'); end
end

f3 = figure('Name', 'Step 3', 'Color', 'w', 'Position', [80 80 1100 400]);
tiledlayout(f3, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
for k = 1:3
    w = [0.1 0.4 1.2];
    [M, tt, ff] = stft(A, fs, t, w(k));
    ax = nexttile; tfshow(ax, tt, ff, M);
    nice(ax, 'time (s)', iff(k == 1, 'frequency (Hz)', ''));
    title(ax, sprintf('window %.1f s', w(k)), 'FontWeight', 'normal');
end
sgtitle(f3, 'the same signal, three window lengths', 'FontSize', 11);
savefig_(p, 3, f3);

para(['The short window pins down WHEN very well and smears the frequency: the ' ...
      'two bursts are sharp in time and fat in frequency. The long window does ' ...
      'the opposite. You cannot have both, and this is not a shortcoming of the ' ...
      'software. To measure a frequency you have to watch for a while, and ' ...
      'whatever you watched for gets blurred together. This is the ' ...
      'time-frequency uncertainty principle, and it is the same trade-off your ' ...
      'lecture called "the cost is a loss in resolution".']);
para(['Roughly: a window of T seconds cannot tell apart frequencies closer ' ...
      'together than about 1/T hertz. A 0.5 s window gives about 2 Hz; a 0.1 s ' ...
      'window about 10 Hz, which is useless in an EEG band. Nothing you can do ' ...
      'escapes this. The only choice you have is where to spend the blur.']);
goon(p);

%% ============================================= 4. THE MORLET
header(4, 'The Morlet wavelet: a sinusoid inside a Gaussian');
para(['Here is the idea that makes the trade-off smarter. The windows above ' ...
      'were all the same length, which means a 4 Hz wave and a 25 Hz wave are ' ...
      'measured over the same stretch of time. But a 4 Hz wave needs a long ' ...
      'stretch to show itself at all: one cycle already takes a quarter of a ' ...
      'second. A 25 Hz wave fits twenty-five cycles into one second. So let the ' ...
      'window LENGTH FOLLOW THE FREQUENCY: always the same number of cycles, ' ...
      'never the same number of seconds.']);
para(['That is a wavelet. Take a sinusoid at the frequency you want, multiply ' ...
      'it by a Gaussian bell, and you have a short burst of that frequency and ' ...
      'nothing else: a Morlet wavelet. Slide it along the signal and ask at every ' ...
      'point how well it matches. Where the signal contains that rhythm, the ' ...
      'match is large. The Gaussian is used rather than any other bell because ' ...
      'it is the one shape that is as compact as the uncertainty principle ' ...
      'allows in both time and frequency at once.']);
para(['The one number you choose is WIDTH: how many cycles fit inside the bell. ' ...
      'We use 5. Low width means a short wavelet: good timing, poor frequency. ' ...
      'High width is the other way round.']);

f4 = figure('Name', 'Step 4', 'Color', 'w', 'Position', [80 80 980 620]);
tiledlayout(f4, 3, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
tw = -1 : 1/fs : 1;
cases = {4, 5; 25, 5; 4, 10};
ttl = {'4 Hz, width 5', '25 Hz, width 5', '4 Hz, width 10'};
for k = 1:3
    [wv, env] = morlet(tw, cases{k,1}, cases{k,2});
    ax = nexttile; hold(ax, 'on');
    plot(ax, tw, real(wv), 'Color', col(1,:), 'LineWidth', 1);
    plot(ax, tw, env, 'Color', col(2,:), 'LineWidth', 1.4);
    plot(ax, tw, -env, 'Color', col(2,:), 'LineWidth', 1.4);
    nice(ax, iff(k == 3, 'time (s)', ''), '');
    xlim(ax, [-0.8 0.8]);
    title(ax, [ttl{k} '   (orange: the Gaussian)'], 'FontWeight', 'normal', 'FontSize', 9);
    sd = cases{k,2} / (2*pi*cases{k,1});
    ax2 = nexttile; [fr, pw] = spectrum1(real(wv), fs);
    plot(ax2, fr, pw/max(pw), 'Color', col(1,:), 'LineWidth', 1.4);
    nice(ax2, iff(k == 3, 'frequency (Hz)', ''), '');
    xlim(ax2, [0 40]);
    title(ax2, sprintf('reaches %+.2f s, about %.1f Hz wide', 3*sd, cases{k,1}/cases{k,2}*2), ...
          'FontWeight', 'normal', 'FontSize', 9);
end
savefig_(p, 4, f4);

para(['Compare the top two rows. At 4 Hz the wavelet is long and narrow in ' ...
      'frequency; at 25 Hz it is short and broad. The same five cycles, very ' ...
      'different lengths in seconds. Compare the first and third rows: at the ' ...
      'same frequency, more cycles means a longer wavelet and a narrower ' ...
      'frequency band. That is the uncertainty trade-off again, now as a dial ' ...
      'you set.']);
g = asknumber(p, ['  QUESTION. With width 5, our 4 Hz wavelet is about 1.2 s long ' ...
    'end to end. How long is the 25 Hz one, in seconds, roughly?']);
if ~isempty(g), fprintf('  You said %g. ', g); else, fprintf('  '); end
para(['About 0.19 s. Five cycles of 25 Hz is 5/25 = 0.2 s of wave, and the ' ...
      'Gaussian is scaled to match. The exact rule: the Gaussian has a standard ' ...
      'deviation of width / (2*pi*frequency), and FieldTrip draws it out to 3 ' ...
      'standard deviations on each side. At 4 Hz that is 5/(2*pi*4) = 0.199 s, ' ...
      'so the wavelet reaches 0.6 s either side. Remember that number: the next ' ...
      'step is about it.']);
goon(p);

%% ============================================= 5. EDGES
header(5, 'Edges: why we re-cut the epochs wider than we plot');
para(['To put a number at time zero and 4 Hz, the wavelet has to lie on top of ' ...
      'the data from -0.6 s to +0.6 s. If your epoch does not reach that far, ' ...
      'the software pads the gap with made-up values, and the number you get is ' ...
      'partly about the padding. The region where this happens is called the ' ...
      'cone of influence: it is widest at the lowest frequency, because that is ' ...
      'where the wavelet is longest.']);
para(['Your ERP epochs run -0.2 to 0.8 s. A baseline at -0.5 s is not even in ' ...
      'them, and at 4 Hz a value at 0 s would need data back to -0.6 s. That is ' ...
      'why cpsy1197_timefreq_prepare reads the recording again and cuts epochs ' ...
      'from -1.2 to 1.5 s, and then plots only -0.5 to 0.8 s. The extra second ' ...
      'at each end is never shown. It is there to be eaten by the wavelets.']);

x = burst(t, 10, 0.0, 0.4) + 0.3*randn(size(t));
f5 = figure('Name', 'Step 5', 'Color', 'w', 'Position', [80 80 980 420]);
tiledlayout(f5, 1, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
narrow = t >= -0.2 & t <= 0.8;
[M, tt, ff] = cwt_(x(narrow), fs, t(narrow));
ax = nexttile; tfshow(ax, tt, ff, M); nice(ax, 'time (s)', 'frequency (Hz)');
title(ax, 'computed from the -0.2 to 0.8 s epoch', 'FontWeight', 'normal');
coi(ax, tt, ff, 5); xlim(ax, [-0.2 0.8]);
[M, tt, ff] = cwt_(x, fs, t);
keep = tt >= -0.2 & tt <= 0.8;
ax = nexttile; tfshow(ax, tt(keep), ff, M(:,keep)); nice(ax, 'time (s)', '');
title(ax, 'computed from -1.2 to 1.5 s, then cropped to the same window', ...
      'FontWeight', 'normal', 'FontSize', 9);
xlim(ax, [-0.2 0.8]);
sgtitle(f5, 'the same 10 Hz burst, the same plotted window', 'FontSize', 11);
savefig_(p, 5, f5);
para(['The dashed lines on the left mark the cone of influence: outside them the ' ...
      'wavelet hangs over the end of the epoch and the value is partly about the ' ...
      'padding. Look at where the two lines cross, at about 5 Hz. Below that ' ...
      'there is NO time point in a one-second epoch where a 4 Hz estimate is ' ...
      'free of padding, not even the middle. The right-hand panel is the same ' ...
      'burst computed from the wide epoch and then cropped to the same window, ' ...
      'and it has no such region, because the data the wavelets needed were ' ...
      'there. This is the whole reason for the extra prepare step.']);
goon(p);

%% ============================================= 6. BASELINE
header(6, '1/f, and why every map is divided by a baseline');
para(['EEG power is not spread evenly over frequencies. There is far more power ' ...
      'at 4 Hz than at 25 Hz, at every moment, in every condition, in every ' ...
      'person. Power falls off roughly as 1 over frequency, with a bump where ' ...
      'the alpha rhythm sits. That background is enormous compared with anything ' ...
      'a stimulus does, so a map of raw power is a picture of the background.']);
nTr = 40;
bgTotal = zeros(nTr, numel(t));
for k = 1:nTr, bgTotal(k,:) = pinknoise(numel(t)) + 0.8*burst(t, 10, -0.1 + 0.6*rand, 0.6); end
[Mraw, tt, ff] = cwtmean(bgTotal, fs, t);
f6 = figure('Name', 'Step 6', 'Color', 'w', 'Position', [80 80 980 420]);
tiledlayout(f6, 1, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
keep = tt >= -0.5 & tt <= 0.8;
ax = nexttile; imagesc(ax, tt(keep), ff, Mraw(:,keep)); axis(ax, 'xy');
colormap(ax, parula); colorbar(ax); nice(ax, 'time (s)', 'frequency (Hz)');
title(ax, 'raw power', 'FontWeight', 'normal');
bl = tt >= -0.5 & tt <= -0.2;
Mdb = 10*log10(Mraw ./ mean(Mraw(:,bl), 2));
ax = nexttile; tfshow2(ax, tt(keep), ff, Mdb(:,keep)); colorbar(ax);
nice(ax, 'time (s)', ''); title(ax, 'the same, in dB against the baseline', 'FontWeight', 'normal');
savefig_(p, 6, f6);
para(['Left, you can see the 1/f slope and nothing else. Right, every value has ' ...
      'been divided by the average power at the same frequency during -0.5 to ' ...
      '-0.2 s, and turned into decibels with 10*log10. Zero now means "the same ' ...
      'as before the stimulus". The simulated alpha burst, invisible on the ' ...
      'left, is the obvious thing on the right.']);
para(['A decibel is a ratio, not an amount: +3 dB is about twice the power, ' ...
      '-3 dB is about half, +1 dB is about 26 percent more. A drop is called ' ...
      'event-related desynchronisation (ERD) and a rise event-related ' ...
      'synchronisation (ERS). They are the two words you need to read a map.']);
goon(p);

%% ============================================= 7. EVOKED, INDUCED, TOTAL
header(7, 'Evoked, induced, total: what survives averaging and what does not');
para(['Now a simulation where we know the answer. Sixty trials, each containing ' ...
      'two things. One is a bump at 0.3 s that is identical on every trial, like ' ...
      'an ERP. The other is a 10 Hz burst that happens at the same time on every ' ...
      'trial but starts at a RANDOM PHASE, like a real alpha response.']);
para(['The small panel top right is the bump on its own, with no noise and no ' ...
      'alpha: it is the ground truth, the thing we know is in there because we ' ...
      'put it there. Compare it with the black average curve beside it. The ' ...
      'average of 60 trials recovers the bump almost exactly, and recovers ' ...
      'almost none of the alpha. That is the whole of this step in one picture.']);
nTr = 60; X = zeros(nTr, numel(t));
bump = 3 * exp(-((t - 0.3).^2) / (2 * 0.06^2));
for k = 1:nTr
    X(k,:) = bump + 2*burst(t, 10, 0.35, 0.5, 2*pi*rand) + pinknoise(numel(t));
end
erp = mean(X, 1);
[Mtot, tt, ff] = cwtmean(X, fs, t);
[Mevo, ~, ~]   = cwtmean(erp, fs, t);
[Mind, ~, ~]   = cwtmean(X - erp, fs, t);
keep = tt >= -0.5 & tt <= 0.8; bl = tt >= -0.5 & tt <= -0.2;

f7 = figure('Name', 'Step 7', 'Color', 'w', 'Position', [80 80 1100 620]);
tiledlayout(f7, 2, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
ax = nexttile([1 2]); hold(ax, 'on');
plot(ax, t, X(1,:), 'Color', [0.7 0.7 0.7]);
plot(ax, t, X(2,:), 'Color', [0.85 0.85 0.85]);
plot(ax, t, erp, 'Color', col(3,:), 'LineWidth', 1.8);
nice(ax, 'time (s)', 'amplitude'); xlim(ax, [-0.5 0.8]);
title(ax, 'two trials (grey) and the average of all 60 (black)', 'FontWeight', 'normal');
ax = nexttile; hold(ax, 'on');
plot(ax, t, bump, 'Color', col(2,:), 'LineWidth', 1.4);
nice(ax, 'time (s)', ''); xlim(ax, [-0.5 0.8]);
title(ax, {'ground truth:', 'the bump added to every trial'}, ...
      'FontWeight', 'normal', 'FontSize', 9);
src = {Mtot, Mevo, Mind};
ttl = {'total', 'evoked (power of the average)', 'induced (average removed first)'};
for k = 1:3
    M = 10*log10(src{k} ./ mean(src{k}(:,bl), 2));
    ax = nexttile; tfshow2(ax, tt(keep), ff, M(:,keep));
    nice(ax, 'time (s)', iff(k == 1, 'frequency (Hz)', ''));
    title(ax, ttl{k}, 'FontWeight', 'normal', 'FontSize', 9); colorbar(ax);
end
savefig_(p, 7, f7);

g = askletter(p, ['  QUESTION. The 10 Hz burst is in every single trial. In which ' ...
    'of the three maps does it show up?' newline ...
    '    a) all three' newline '    b) total and evoked' newline ...
    '    c) total and induced' newline '  > '], 3);
if ~isempty(g), fprintf('  You said %c. ', 'a'+g-1); else, fprintf('  '); end
para(['c. Total and induced. The burst starts at a random phase, so across ' ...
      'trials its peaks and troughs land in different places and the average ' ...
      'cancels them out: the black average curve has almost no 10 Hz in it, and ' ...
      'neither does the evoked map. The bump, which is identical every time, ' ...
      'survives averaging perfectly and dominates the evoked map at low ' ...
      'frequencies. Taking the average out of every trial leaves the burst ' ...
      'untouched, which is the induced map.']);
para(['This is the thing an ERP cannot do. An ERP IS the average, so it only ' ...
      'ever shows you the evoked part. Everything that happens at a reliable ' ...
      'time but an unreliable phase is invisible to it, and is exactly what the ' ...
      'induced map is for. When you see alpha desynchronisation in your own ' ...
      'data, that is activity the ERP threw away.']);
goon(p);

%% ============================================= 8. YOUR DATA
header(8, 'Your own data');
para(['The three figures of cpsy1197_timefreq are the same three pictures you ' ...
      'just saw, computed from real recordings: a map per condition, the ' ...
      'baseline step, and the evoked/induced split. The settings are the ones ' ...
      'this tour arrived at: Morlet wavelets, width 5, 4 to 25 Hz, estimated ' ...
      'every 20 ms from -0.5 to 0.8 s, out of epochs cut from -1.2 to 1.5 s, ' ...
      'in decibels against a -0.5 to -0.2 s baseline pooled over conditions.']);
fprintf('  Run these two lines:\n');
fprintf('    cpsy1197_timefreq_prepare(''%s'')     %% about 15 s per recording\n', p.where);
fprintf('    cpsy1197_timefreq(''%s'')\n\n', p.where);
para(['Read the maps with the two words from step 6. Blue after the stimulus is ' ...
      'desynchronisation, red is synchronisation. And remember what you learned ' ...
      'about the cluster test: a blob of colour is not a result until something ' ...
      'has told you how often a blob that size turns up by chance.']);
fprintf('\n==== END OF THE TOUR ====\n\n');
end

% ===========================================================================
% signals
% ===========================================================================
function y = burst(t, f, centre, dur, phase)
% a sinusoid at f, alive for dur seconds around centre, faded in and out
if nargin < 5, phase = 0; end
y = sin(2*pi*f*(t - centre) + phase) .* exp(-((t - centre).^2) / (2 * (dur/4)^2));
end

function w = hannwin(n)
% A Hann taper, written out rather than taken from the Signal Processing
% Toolbox, which not everyone has. It rises from 0 to 1 and back, so a piece
% of signal multiplied by it has no sharp edge at either end.
w = 0.5 * (1 - cos(2*pi*(0:n-1)/(n-1)));
end

function y = pinknoise(n)
% noise whose power falls off as 1/f, like the EEG background
w = randn(1, n); F = fft(w);
f = [1:ceil(n/2), floor(n/2):-1:1]; f(f < 1) = 1;
y = real(ifft(F ./ sqrt(f)));
y = y / std(y);
end

function [wv, env] = morlet(t, f, width)
% a Morlet wavelet: a complex sinusoid times a Gaussian of sd width/(2*pi*f)
sd  = width / (2*pi*f);
env = exp(-t.^2 / (2*sd^2));
wv  = env .* exp(1i*2*pi*f*t);
end

% ===========================================================================
% transforms, written out so you can read them
% ===========================================================================
function [fr, pw] = spectrum1(x, fs)
n  = numel(x); X = fft(x .* hannwin(n));
pw = abs(X(1:floor(n/2))).^2; fr = (0:floor(n/2)-1) * fs / n;
end

function [M, tt, ff] = stft(x, fs, t, win)
% the short-time Fourier transform: one tapered window at a time
ff = 1:0.5:30; step = round(0.02*fs); half = round(win/2*fs);
idx = (half+1) : step : (numel(x)-half);
tt  = t(idx); M = zeros(numel(ff), numel(idx));
for k = 1:numel(idx)
    seg = x(idx(k)-half : idx(k)+half);
    seg = seg .* hannwin(numel(seg));          % the taper, so there are no edges
    [fr, pw] = spectrum1(seg, fs);
    M(:,k) = interp1(fr, pw, ff, 'linear', 0);
end
end

function [M, tt, ff] = cwt_(x, fs, t, width)
% convolution with Morlet wavelets, one frequency at a time
if nargin < 4, width = 5; end
ff = 4:1:25; step = round(0.02*fs);
idx = 1:step:numel(x); tt = t(idx); M = zeros(numel(ff), numel(idx));
for k = 1:numel(ff)
    sd = width/(2*pi*ff(k)); tw = -3*sd : 1/fs : 3*sd;
    wv = morlet(tw, ff(k), width); wv = wv / sum(abs(wv));
    c  = conv(x, wv, 'same');
    M(k,:) = abs(c(idx)).^2;
end
end

function [M, tt, ff] = cwtmean(X, fs, t)
% the same, averaged over the rows of X (the trials)
for k = 1:size(X,1)
    [m, tt, ff] = cwt_(X(k,:), fs, t);
    if k == 1, M = m; else, M = M + m; end
end
M = M / size(X,1);
end

% ===========================================================================
% drawing and asking
% ===========================================================================
function tfshow(ax, tt, ff, M)
imagesc(ax, tt, ff, M); axis(ax, 'xy'); colormap(ax, parula);
set(ax, 'Box', 'off', 'TickDir', 'out');
xline(ax, 0, 'Color', [1 1 1], 'LineWidth', 0.8);
end

function tfshow2(ax, tt, ff, M)
imagesc(ax, tt, ff, M); axis(ax, 'xy');
z = prctile(abs(M(:)), 99); set(ax, 'CLim', [-z z]);
n = 128; a = linspace(0,1,n)';
colormap(ax, [[a a ones(n,1)]; [ones(n,1) flipud(a) flipud(a)]]);
set(ax, 'Box', 'off', 'TickDir', 'out');
xline(ax, 0, 'Color', [0.2 0.2 0.2], 'LineWidth', 0.8);
end

function coi(ax, tt, ff, width)
% the cone of influence: 3 standard deviations of the wavelet at each frequency
reach = 3 * width ./ (2*pi*ff);
hold(ax, 'on');
plot(ax, min(tt) + reach, ff, 'w--', 'LineWidth', 1.4);
plot(ax, max(tt) - reach, ff, 'w--', 'LineWidth', 1.4);
end

function nice(ax, xl, yl)
set(ax, 'Box', 'off', 'TickDir', 'out', 'FontSize', 9);
xlabel(ax, xl); ylabel(ax, yl);
end

function savefig_(p, k, fig)
if isempty(p.figures) || ~isgraphics(fig), return; end
exportgraphics(fig, fullfile(p.figures, sprintf('tf_tutorial_step%d.png', k)), 'Resolution', 130);
end

function header(k, s)
fprintf('\n==== STEP %d of 8. %s ====\n\n', k, s);
end

function para(s)
fprintf('%s\n\n', wrap(s, '  '));
end

function out = wrap(s, ind)
w = strsplit(strtrim(s), ' '); out = ''; line = ind;
for k = 1:numel(w)
    if numel(line) + numel(w{k}) > 90 && numel(line) > numel(ind)
        out = [out line newline]; line = ind; %#ok<AGROW>
    end
    if numel(line) > numel(ind), line = [line ' ']; end %#ok<AGROW>
    line = [line w{k}]; %#ok<AGROW>
end
out = [out line];
end

function goon(p)
if p.wait, input('  [Enter to go on] ', 's'); fprintf('\n'); end
end

function x = asknumber(p, q)
x = [];
fprintf('%s\n', wrap(q, '  '));
if ~p.wait, fprintf('  (no answer, the script runs without stops)\n'); return; end
x = str2double(input('  > ', 's'));
if isnan(x), x = []; fprintf('  No number, never mind.\n'); end
end

function k = askletter(p, q, n)
k = [];
if ~p.wait, fprintf('%s\n  (no answer, the script runs without stops)\n', strtrim(q)); return; end
s = lower(strtrim(input(q, 's')));
if ~isempty(s) && s(1) >= 'a' && s(1) < 'a' + n, k = s(1) - 'a' + 1; end
end

function r = iff(c, a, b)
if c, r = a; else, r = b; end
end

function v = ft_getoptlocal(s, f, d)
if isstruct(s) && isfield(s, f), v = s.(f); else, v = d; end
end
