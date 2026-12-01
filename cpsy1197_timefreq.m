function ga = cpsy1197_timefreq(where, params)
% CPSY1197_TIMEFREQ  Grand-average time-frequency maps, and the figures for them.
%
%   ga = cpsy1197_timefreq('data')
%   ga = cpsy1197_timefreq('data', struct('experiment', 'N170'))
%   ga = cpsy1197_timefreq('data', struct('channel', 'Oz'))
%
% It reads the <id>_<exp>_tf.mat files that cpsy1197_timefreq_prepare wrote,
% turns raw power into decibels against the pre-stimulus baseline, averages
% the participants, and draws six figures. It takes a few seconds: all the
% slow work happened in the prepare step.
%
% WHAT COMES OUT, FIGURE BY FIGURE
%   1  _channel      the result. Both conditions and their difference, as a
%                    map of frequency against time at one channel.
%   2  _absolute     the same data before and after the baseline step, to
%                    show what the baseline step is for.
%   3  _evokedinduced  total power split into the part that is phase-locked
%                    to the stimulus (evoked, the ERP) and the part that is
%                    not (induced).
%   4  _bands        theta, alpha and beta over time, with standard errors.
%                    The same information as figure 1, easier to read.
%   5  _topography   where on the head the difference sits.
%   6  _individual   every participant's difference map, so you can see
%                    whether the average is carried by two people.
%
% THE BASELINE, AND WHY IT IS IN DECIBELS
%   Raw EEG power falls off steeply with frequency: there is far more power
%   at 4 Hz than at 25 Hz, in every condition, at every moment. Plotted raw,
%   that 1/f slope is all you see. So each value is divided by the power at
%   the same channel and frequency during the baseline, and the result is
%   put in decibels, 10*log10. Now 0 means "the same as before the
%   stimulus", +1 means about 26% more power, -1 about 21% less, and every
%   frequency is on one readable scale.
%
%   The baseline is taken from the two conditions pooled, not from each
%   condition separately. Targets and standards are interleaved in the same
%   block, so before the stimulus appears nothing distinguishes them: any
%   difference there is noise, and giving each condition its own baseline
%   would push that noise into the result. It is also done per participant,
%   before averaging, because the raw scale differs from head to head.
%
% params (all optional)
%   experiment   'P3b', 'N170' or 'N400'. Default: whatever it finds (asks if several).
%   channel      default: the channel of the ERP, Pz / PO8 / CPz. Posterior
%                channels (Oz, O1, O2, POz) show the alpha effect best.
%   baseline     s, the window the power is divided by. Default [-0.5 -0.2].
%   band         Hz, the band of figure 5 and of the printed numbers. Default [8 12].
%   window       s, the window of figure 5 and of the printed numbers. Default [0.2 0.6].
%   minTrials    a participant with fewer trials than this in either
%                condition is left out. Default 20, which is HIGHER than the
%                10 that cpsy1197_average_across uses, on purpose. Power is
%                a squared quantity and its noise falls off as 1/sqrt(n), so
%                a map built from 12 trials is about twice as noisy as one
%                built from 50 and pulls the group average around. An ERP
%                from 12 trials is merely weak; a power map from 12 trials
%                is actively misleading.
%   subjects     participant numbers to use. Default: all.
%   save         false: draw the figures but write nothing. Default true.
%   stats        true: also run the cluster-based permutation test over
%                channels x frequency x time, the same test as
%                cpsy1197_cluster_test but with one more dimension. Off by
%                default because it takes a minute or two. The settings
%                clusteralpha, alpha, minnbchan, seed and statlatency are
%                the same as in cpsy1197_cluster_test and have the same
%                defaults. The test is always run twice: once on the window
%                after the stimulus, and once on the pre-stimulus baseline
%                as a control, where nothing should be found.
%
% OUT
%   ga.db        grand average in dB, per condition, and ga.db.difference
%   ga.perSubject  each participant's map, participants along the first dimension
%   ga.subjects, ga.excluded, ga.amplitude (the table of printed numbers)
%
% See also CPSY1197_TIMEFREQ_PREPARE, CPSY1197_TIMEFREQ_TUTORIAL, CPSY1197_CLUSTER_TEST

if nargin < 1, where  = 'data'; end
if nargin < 2, params = struct(); end
if isempty(which('ft_defaults'))
    error(['FieldTrip is not on your MATLAB path. Run addpath with your ' ...
           'FieldTrip folder, then cpsy1197_check.']);
end
global ft_default %#ok<GVMIS>
ftBefore  = ft_default;
ftRestore = onCleanup(@() restoreft(ftBefore)); %#ok<NASGU>
ft_default.showcallinfo = 'no';
ft_default.trackusage   = false;
ft_defaults;
ft_info off; ft_notice off;

p.experiment = ft_getopt(params, 'experiment', '');
p.channel    = ft_getopt(params, 'channel',    '');
p.baseline   = ft_getopt(params, 'baseline',   [-0.5 -0.2]);
p.band       = ft_getopt(params, 'band',       [8 12]);
p.window     = ft_getopt(params, 'window',     [0.2 0.6]);
p.minTrials  = ft_getopt(params, 'minTrials',  20);
p.subjects   = ft_getopt(params, 'subjects',   []);
p.save       = ft_getopt(params, 'save',       true);
p.stats      = ft_getopt(params, 'stats',      false);   % the cluster test, see below
p.statlatency = ft_getopt(params, 'statlatency', [0 0.8]);
p.clusteralpha = ft_getopt(params, 'clusteralpha', 0.05);
p.alpha        = ft_getopt(params, 'alpha',        0.05);
p.minnbchan    = ft_getopt(params, 'minnbchan',    2);
p.seed         = ft_getopt(params, 'seed',         42);
p.layout     = fullfile(fileparts(which('ft_defaults')), 'template', 'layout', 'easycapM1.mat');

% The channel of each experiment's ERP, the same table as cpsy1197_average_within.
DEFCHAN = struct('P3b', 'Pz', 'N170', 'PO8', 'N400', 'CPz');

%% ---------------------------------------------------------------- THE FILES
if ~isfolder(where)
    error(['Give the folder that holds your participant folders, for example ' ...
           'cpsy1197_timefreq(''data''). %s is not a folder.'], where);
end
d = dir(fullfile(where, '**', '*_tf.mat'));
if isempty(d)
    error(['No *_tf.mat found under %s. Run cpsy1197_timefreq_prepare(''%s'') ' ...
           'first; it takes about 15 s per recording.'], where, where);
end
files = arrayfun(@(x) fullfile(x.folder, x.name), d, 'UniformOutput', false);

T = cell(size(files)); subj = zeros(size(files)); expt = cell(size(files));
for k = 1:numel(files)
    T{k} = load(files{k});
    [~, b] = fileparts(files{k});
    id = regexp(b, '^(\d+)_', 'tokens', 'once');
    subj(k) = str2double(id{1});
    expt{k} = T{k}.experiment;
end

if isempty(p.experiment)
    u = unique(expt);
    if numel(u) == 1
        p.experiment = u{1};
    else
        fprintf('\nThe folder holds more than one experiment.\n');
        for k = 1:numel(u), fprintf('  %d  %s\n', k, u{k}); end
        c = input(sprintf('Which one? Type 1 to %d, or 0 to stop: ', numel(u)));
        if isequal(c, 0), fprintf('Stopped.\n'); ga = []; return; end
        p.experiment = u{c};
    end
end
sel = strcmp(expt, p.experiment);
T = T(sel); subj = subj(sel); files = files(sel);
if ~isempty(p.subjects)
    sel = ismember(subj, p.subjects);
    T = T(sel); subj = subj(sel); files = files(sel);
end
if isempty(p.channel), p.channel = DEFCHAN.(p.experiment); end

fprintf('\n=== CPSY 1197 time-frequency across participants: %s ===\n', p.experiment);

%% ------------------------------------------- WHO GOES IN, WHO STAYS OUT
conds = T{1}.conditions; c1 = conds{1}; c2 = conds{2};
keep = true(size(T)); excluded = struct('subject', {}, 'reason', {}); seen = [];
for k = 1:numel(T)
    if ismember(subj(k), seen)
        fprintf('  Participant %d appears twice. The first file is used.\n', subj(k));
        keep(k) = false; continue
    end
    seen(end+1) = subj(k); %#ok<AGROW>
    n1 = T{k}.nTrials.(c1); n2 = T{k}.nTrials.(c2);
    if min(n1, n2) < p.minTrials
        why = sprintf('only %d %s and %d %s trials, fewer than %d', n1, c1, n2, c2, p.minTrials);
        fprintf(['  Participant %d left out: %s.\n' ...
                 '    (The limit is higher here than for the ERP: power from few trials is\n' ...
                 '     noisy, and a noisy map drags the average more than a noisy ERP does.)\n'], ...
                subj(k), why);
        excluded(end+1) = struct('subject', subj(k), 'reason', why); %#ok<AGROW>
        keep(k) = false;
    end
end
T = T(keep); subj = subj(keep);
[subj, ord] = sort(subj); T = T(ord);
N = numel(T);
if N < 2
    error('cpsy1197:timefreq:fewparticipants', ...
          'Need at least 2 participants, have %d.', N);
end

freq = T{1}.total.(c1).freq;
time = T{1}.total.(c1).time;
lab  = T{1}.total.(c1).label;
ci   = find(strcmpi(lab, p.channel), 1);
if isempty(ci)
    error('cpsy1197:timefreq:nochannel', 'No channel called %s. There are: %s', ...
          p.channel, strjoin(lab', ', '));
end
ti = time >= p.baseline(1) & time <= p.baseline(2);
if ~any(ti)
    error('cpsy1197:timefreq:nobaseline', ...
          'The baseline %g to %g s is outside the map, which runs %g to %g s.', ...
          p.baseline, min(time), max(time));
end

fprintf('  %d participants: %s\n', N, mat2str(subj(:)'));
fprintf('  channel %s, baseline %g to %g s, pooled over both conditions\n', ...
        p.channel, p.baseline);

%% ----------------------------------------------- DECIBELS, PER PARTICIPANT
% For each participant: one baseline per channel and frequency, from the two
% conditions pooled, then 10*log10 of every value divided by it.
sz = [numel(lab) numel(freq) numel(time)];
db = struct(); ind = struct(); evo = struct();
for f = {c1, c2}
    db.(f{1})  = zeros([N sz]);
    ind.(f{1}) = zeros([N sz]);
    evo.(f{1}) = zeros([N sz]);
end
raw = zeros([N sz]);                 % absolute power, for figure 2
for k = 1:N
    P1 = double(T{k}.total.(c1).powspctrm);
    P2 = double(T{k}.total.(c2).powspctrm);
    % one baseline value per channel and frequency, from both conditions
    B  = mean((P1(:,:,ti) + P2(:,:,ti)) / 2, 3, 'omitnan');   % chan x freq
    B  = repmat(B, 1, 1, sz(3));
    db.(c1)(k,:,:,:) = 10*log10(P1 ./ B);
    db.(c2)(k,:,:,:) = 10*log10(P2 ./ B);
    raw(k,:,:,:)     = (P1 + P2) / 2;

    % Evoked and induced power get their OWN baselines, not the total one.
    % The average of n trials has about 1/n of the noise power of a single
    % trial, so evoked power is roughly 15 dB below total power everywhere,
    % before and after the stimulus alike. Divided by the total baseline
    % that offset is all you would see. Divided by its own baseline, each
    % map answers the question that matters: did THIS kind of power change
    % when the stimulus arrived?
    Ei = double(T{k}.evoked.(c1).powspctrm);  Ej = double(T{k}.evoked.(c2).powspctrm);
    Ii = double(T{k}.induced.(c1).powspctrm); Ij = double(T{k}.induced.(c2).powspctrm);
    Be = repmat(mean((Ei(:,:,ti) + Ej(:,:,ti))/2, 3, 'omitnan'), 1, 1, sz(3));
    Bi = repmat(mean((Ii(:,:,ti) + Ij(:,:,ti))/2, 3, 'omitnan'), 1, 1, sz(3));
    evo.(c1)(k,:,:,:) = 10*log10(Ei ./ Be);  evo.(c2)(k,:,:,:) = 10*log10(Ej ./ Be);
    ind.(c1)(k,:,:,:) = 10*log10(Ii ./ Bi);  ind.(c2)(k,:,:,:) = 10*log10(Ij ./ Bi);
end
dbDiff = db.(c1) - db.(c2);

ga = struct();
ga.experiment = p.experiment; ga.subjects = subj(:)'; ga.excluded = excluded;
ga.channel = p.channel; ga.freq = freq; ga.time = time; ga.label = lab;
ga.params = p; ga.nTrials = cellfun(@(t) t.nTrials.(c1), T);
ga.db = struct(c1, squeeze(mean(db.(c1), 1)), c2, squeeze(mean(db.(c2), 1)), ...
               'difference', squeeze(mean(dbDiff, 1)));
ga.perSubject = struct(c1, db.(c1), c2, db.(c2), 'difference', dbDiff);
ga.induced = struct(c1, squeeze(mean(ind.(c1), 1)), c2, squeeze(mean(ind.(c2), 1)));
ga.evoked  = struct(c1, squeeze(mean(evo.(c1), 1)), c2, squeeze(mean(evo.(c2), 1)));
ga.absolute = squeeze(mean(raw, 1));

%% -------------------------------------------------------- THE NUMBERS
fi = freq >= p.band(1)   & freq <= p.band(2);
wi = time >= p.window(1) & time <= p.window(2);
amp = zeros(N, 3);
for k = 1:N
    amp(k,1) = mean(db.(c1)(k, ci, fi, wi), 'all');
    amp(k,2) = mean(db.(c2)(k, ci, fi, wi), 'all');
end
amp(:,3) = amp(:,1) - amp(:,2);
ga.amplitude = array2table(amp, 'VariableNames', {c1, c2, 'difference'}, ...
                           'RowNames', arrayfun(@(s) sprintf('P%d', s), subj(:), 'UniformOutput', false));

fprintf('\nPower change at %s, %g to %g ms, relative to baseline (dB).\n', ...
        p.channel, p.window*1000);
fprintf('Mean over %d participants, standard error in brackets:\n\n', N);
fprintf('  %-8s %16s %16s %16s\n', 'band', c1, c2, 'difference');
BANDS = {'theta', [4 7]; 'alpha', [8 12]; 'beta', [13 25]};
ga.bands = struct();
for b = 1:size(BANDS, 1)
    bsel = freq >= BANDS{b,2}(1) & freq <= BANDS{b,2}(2);
    row  = zeros(N, 3);
    row(:,1) = mean(db.(c1)(:, ci, bsel, wi), [2 3 4]);
    row(:,2) = mean(db.(c2)(:, ci, bsel, wi), [2 3 4]);
    row(:,3) = row(:,1) - row(:,2);
    fprintf('  %-8s', sprintf('%s', BANDS{b,1}));
    for k = 1:3
        fprintf(' %10.2f (%.2f)', mean(row(:,k)), std(row(:,k))/sqrt(N));
    end
    fprintf('\n');
    ga.bands.(BANDS{b,1}) = row;
end
fprintf('\n  A negative number is less power than before the stimulus\n');
fprintf('  (desynchronisation, ERD), a positive one is more (ERS).\n');
% How noisy is each participant's map? The outlier rule below looks at one
% number per participant and cannot see a map that is simply noisy
% everywhere, which is what too few trials produces. This looks at that
% directly: the spread of each difference map, against the group's median.
spread = std(reshape(dbDiff, N, []), 0, 2);
ga.spread = spread;
noisy = spread > 1.5 * median(spread);
if any(noisy)
    fprintf('\nParticipants whose whole map is noisier than the rest (spread > 1.5x the median):\n');
    for k = find(noisy)'
        fprintf('  P%-3d  spread %.2f dB (median %.2f), %d and %d trials\n', subj(k), ...
                spread(k), median(spread), T{k}.nTrials.(c1), T{k}.nTrials.(c2));
    end
    fprintf(['  A noisy map is not a wrong map, but it adds variance without adding\n' ...
             '  signal. Check figure 6, and try leaving them out to see if anything moves:\n' ...
             '    cpsy1197_timefreq(''%s'', struct(''subjects'', [%s]))\n'], ...
            where, strtrim(sprintf('%d ', subj(~noisy))));
end

fprintf('\nParticipants far from the others (more than 2.5 SD from the mean):\n');
anyout = false;
for k = 1:3
    z = abs(amp(:,k) - mean(amp(:,k))) / max(std(amp(:,k)), eps);
    if any(z > 2.5)
        fprintf('  %-12s %s\n', ga.amplitude.Properties.VariableNames{k}, ...
                mat2str(subj(z > 2.5)));
        anyout = true;
    end
end
if ~anyout, fprintf('  none\n'); end

%% ---------------------------------------------------------------- FIGURES
cmap = diverging();
D1 = squeeze(ga.db.(c1)(ci,:,:));
D2 = squeeze(ga.db.(c2)(ci,:,:));
DD = squeeze(ga.db.difference(ci,:,:));
zc = prctile(abs([D1(:); D2(:)]), 99);
zd = prctile(abs(DD(:)), 99);

% --- 1. the result -------------------------------------------------------
f1 = figure('Name', 'Time-frequency', 'Color', 'w', 'Position', [60 60 1180 380]);
tiledlayout(f1, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
panels = {D1, D2, DD};
ttls   = {c1, c2, sprintf('%s minus %s', c1, c2)};
zlims  = {[-zc zc], [-zc zc], [-zd zd]};
for k = 1:3
    ax = nexttile; tfmap(ax, time, freq, panels{k}, zlims{k}, cmap);
    title(ax, ttls{k}, 'FontWeight', 'normal');
    if k == 1, ylabel(ax, 'frequency (Hz)'); end
    xlabel(ax, 'time (s)');
    cb = colorbar(ax); cb.Label.String = 'dB vs baseline';
end
sgtitle(f1, sprintf('%s at %s, N = %d', p.experiment, p.channel, N), 'FontSize', 11);

% --- 2. why the baseline step exists -------------------------------------
f2 = figure('Name', 'Absolute and baselined', 'Color', 'w', 'Position', [60 60 820 380]);
tiledlayout(f2, 1, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
A = squeeze(ga.absolute(ci,:,:));
ax = nexttile; imagesc(ax, time, freq, A); axis(ax, 'xy');
colormap(ax, parula); cb = colorbar(ax); cb.Label.String = 'power (uV^2)';
decorate(ax, 'absolute power: the alpha rhythm and the 1/f background');
ylabel(ax, 'frequency (Hz)'); xlabel(ax, 'time (s)');
ax = nexttile; tfmap(ax, time, freq, (D1 + D2)/2, [-zc zc], cmap);
cb = colorbar(ax); cb.Label.String = 'dB vs baseline';
title(ax, 'the same data, divided by the baseline', 'FontWeight', 'normal');
xlabel(ax, 'time (s)');
sgtitle(f2, sprintf('%s at %s, both conditions pooled', p.experiment, p.channel), 'FontSize', 11);

% --- 3. evoked, induced, total -------------------------------------------
f3 = figure('Name', 'Evoked and induced', 'Color', 'w', 'Position', [60 60 1180 380]);
tiledlayout(f3, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
E = squeeze(ga.evoked.(c1)(ci,:,:)); I = squeeze(ga.induced.(c1)(ci,:,:));
src = {D1, E, I};
ttls = {'total: power of every trial, then averaged', ...
        'evoked: the ERP first, then its power', ...
        'induced: the ERP taken out of each trial'};
% Each panel keeps its own scale: evoked power changes by much more than
% total power does, and one shared scale would flatten the other two.
for k = 1:3
    ze = prctile(abs(src{k}(:)), 99);
    ax = nexttile; tfmap(ax, time, freq, src{k}, [-ze ze], cmap);
    title(ax, ttls{k}, 'FontWeight', 'normal', 'FontSize', 9);
    if k == 1, ylabel(ax, 'frequency (Hz)'); end
    xlabel(ax, 'time (s)');
    cb = colorbar(ax); cb.Label.String = 'dB';
end
sgtitle(f3, sprintf('%s, %s at %s, N = %d', p.experiment, c1, p.channel, N), 'FontSize', 11);

% --- 4. the bands over time ----------------------------------------------
f4 = figure('Name', 'Bands', 'Color', 'w', 'Position', [60 60 760 820]);
tiledlayout(f4, 3, 1, 'Padding', 'compact', 'TileSpacing', 'compact');
col = [0.00 0.45 0.74; 0.85 0.33 0.10];
for b = 1:3
    ax = nexttile; hold(ax, 'on');
    sel = freq >= BANDS{b,2}(1) & freq <= BANDS{b,2}(2);
    for k = 1:2
        cn = conds{k};
        X  = squeeze(mean(db.(cn)(:, ci, sel, :), 3));         % N x time
        shade(ax, time, mean(X, 1), std(X, 0, 1)/sqrt(N), col(k,:));
    end
    yline(ax, 0, 'Color', [0.6 0.6 0.6], 'HandleVisibility', 'off');
    xline(ax, 0, 'Color', [0.6 0.6 0.6], 'HandleVisibility', 'off');
    set(ax, 'Box', 'off', 'TickDir', 'out', 'XLim', [min(time) max(time)]);
    ylabel(ax, 'dB');
    title(ax, sprintf('%s, %g to %g Hz', BANDS{b,1}, BANDS{b,2}), 'FontWeight', 'normal');
    if b == 1, legend(ax, conds(1:2), 'Location', 'best', 'Box', 'off'); end
    if b == 3, xlabel(ax, 'time (s)'); end
end
sgtitle(f4, sprintf('%s at %s, N = %d, shaded: one standard error', ...
        p.experiment, p.channel, N), 'FontSize', 11);

% --- 5. the topography ----------------------------------------------------
f5 = figure('Name', 'Topography', 'Color', 'w', 'Position', [60 60 1000 340]);
src = {ga.db.(c1), ga.db.(c2), ga.db.difference};
ttls = {c1, c2, sprintf('%s minus %s', c1, c2)};
zt = max(abs([mean(src{1}(:,fi,wi), [2 3]); mean(src{2}(:,fi,wi), [2 3])]));
zdt = max(abs(mean(src{3}(:,fi,wi), [2 3])));
zl = {[-zt zt], [-zt zt], [-zdt zdt]};
for k = 1:3
    subplot(1, 3, k);
    F = struct('label', {lab}, 'freq', freq, 'time', time, ...
               'dimord', 'chan_freq_time', 'powspctrm', src{k});
    cfg = []; cfg.layout = p.layout; cfg.xlim = p.window; cfg.ylim = p.band;
    cfg.zlim = zl{k}; cfg.figure = 'gca'; cfg.colorbar = 'yes'; cfg.comment = 'no';
    cfg.colormap = cmap;
    ft_topoplotTFR(cfg, F);
    title(sprintf('%s\n%g-%g Hz, %d to %d ms (dB)', ttls{k}, p.band, round(p.window*1000)));
end

% --- 6. every participant -------------------------------------------------
nc = ceil(sqrt(N)); nr = ceil(N/nc);
f6 = figure('Name', 'Individual maps', 'Color', 'w', 'Position', [60 60 180*nc 150*nr]);
tiledlayout(f6, nr, nc, 'Padding', 'compact', 'TileSpacing', 'compact');
zi = prctile(abs(dbDiff(:, ci, :, :)), 99, 'all');
for k = 1:N
    ax = nexttile; tfmap(ax, time, freq, squeeze(dbDiff(k, ci, :, :)), [-zi zi], cmap);
    if noisy(k)
        title(ax, sprintf('P%d  (noisy)', subj(k)), 'FontWeight', 'normal', ...
              'FontSize', 9, 'Color', [0.75 0.1 0.1]);
    else
        title(ax, sprintf('P%d', subj(k)), 'FontWeight', 'normal', 'FontSize', 9);
    end
    set(ax, 'XTick', [], 'YTick', []);
end
sgtitle(f6, sprintf('%s minus %s at %s, one map per participant (same scale)', ...
        c1, c2, p.channel), 'FontSize', 11);

%% --------------------------------------------------- THE CLUSTER TEST
% The same test as cpsy1197_cluster_test. Nothing about it changes because
% the data gained a dimension: neighbouring points that pass the threshold
% join into a blob, each blob gets the sum of its t-values, the largest blob
% is compared with the largest blob of each condition swap. The only
% difference is that a point now has neighbours in frequency as well as in
% channel and time, so the blobs are three-dimensional.
stat = [];
if p.stats
    nPossible = 2^N;
    if nPossible <= 5000, nrand = 'all'; else, nrand = 5000; end
    if ischar(nrand), pmin = 2/nPossible; else, pmin = 2/(nrand+1); end

    [~, lay] = evalc('ft_prepare_layout(struct(''layout'', p.layout, ''feedback'', ''no''))');
    inLay = ismember(lab, lay.label);
    cfgn = []; cfgn.method = 'triangulation'; cfgn.layout = p.layout;
    cfgn.channel = lab(inLay); cfgn.feedback = 'no';
    [~, neighbours] = evalc('ft_prepare_neighbours(cfgn)');

    one = @(X) struct('powspctrm', X, 'label', {lab}, 'freq', freq, 'time', time, ...
                      'dimord', 'subj_chan_freq_time');
    A = one(db.(c1)); B = one(db.(c2));

    cfg                  = [];
    cfg.channel          = lab(inLay);
    cfg.latency          = p.statlatency;
    cfg.parameter        = 'powspctrm';
    cfg.method           = 'montecarlo';
    cfg.statistic        = 'ft_statfun_depsamplesT';
    cfg.correctm         = 'cluster';
    cfg.clusteralpha     = p.clusteralpha;
    cfg.clusterstatistic = 'maxsum';
    cfg.minnbchan        = p.minnbchan;
    cfg.neighbours       = neighbours;
    cfg.tail             = 0; cfg.clustertail = 0;
    cfg.alpha            = p.alpha;
    cfg.correcttail      = 'prob';
    cfg.numrandomization = nrand;
    cfg.randomseed       = p.seed;
    cfg.design           = [1:N 1:N; ones(1,N) 2*ones(1,N)];
    cfg.uvar = 1; cfg.ivar = 2;

    fprintf('\n=== Cluster test over channels x frequency x time: %s ===\n', p.experiment);
    fprintf('  %s minus %s, %d participants\n', c1, c2, N);
    fprintf('  %d channels x %d frequencies x %d time points = %d points\n', ...
            sum(inLay), numel(freq), sum(time >= p.statlatency(1) & time <= p.statlatency(2)), ...
            sum(inLay)*numel(freq)*sum(time >= p.statlatency(1) & time <= p.statlatency(2)));
    if ischar(nrand)
        fprintf('  every possible swap (%d), so the p-value is exact\n', nPossible);
    else
        fprintf('  %d random swaps (seed %d)\n', nrand, p.seed);
    end
    if pmin >= p.alpha
        fprintf(['  NOTE: the smallest p this can return is %.4f, so it cannot reach %g.\n' ...
                 '  You need at least 6 participants for the test to be able to decide.\n'], pmin, p.alpha);
    end
    fprintf('  running, this can take a minute ...\n');
    [~, stat] = evalc('ft_freqstatistics(cfg, A, B)');
    ga.stat = stat;
    reportclusters(stat, pmin, p.alpha);

    % ---------------------------------------------------- THE CONTROL
    % The same test, on the window BEFORE the stimulus. Nothing has
    % happened there yet, so a difference found there cannot have been
    % caused by the stimulus. It is not forced to zero: the baseline makes
    % the two conditions average to 0 dB together, not separately, so their
    % difference is free to be whatever the data says.
    cfgc = cfg; cfgc.latency = p.baseline;
    fprintf('--- control: the same test on the pre-stimulus window, %g to %g s ---\n', p.baseline);
    [~, statPre] = evalc('ft_freqstatistics(cfgc, A, B)');
    ga.statPrestim = statPre;
    bestPre = smallestp(statPre);
    if isinf(bestPre)
        fprintf('  No cluster formed before the stimulus. The conditions start out alike.\n\n');
    elseif bestPre >= p.alpha
        fprintf('  Nothing significant before the stimulus (smallest p = %.4f). Good.\n\n', bestPre);
    else
        fprintf(['  A cluster BEFORE the stimulus reaches p = %.4f.\n' ...
                 '  The stimulus cannot have caused it, so something else separates the\n' ...
                 '  conditions already. The usual reason is the previous trial: stimuli are\n' ...
                 '  about 1.4 s apart here and the response to one is still dying away when\n' ...
                 '  the next arrives, so a trial''s baseline carries the tail of the trial\n' ...
                 '  before it, and what comes before a target is not what comes before a\n' ...
                 '  standard. Compare the sizes before you worry: if the effect after the\n' ...
                 '  stimulus is much larger, or has the opposite sign, it is not the same\n' ...
                 '  thing. The band table above gives you both.\n\n'], bestPre);
    end
end

%% ------------------------------------------------------------------- SAVE
if p.save
    base = fullfile(where, sprintf('grandavg_tf_%s', p.experiment));
    save([base '.mat'], '-struct', 'ga');
    exportgraphics(f1, [base '_channel.png'],       'Resolution', 150);
    exportgraphics(f2, [base '_absolute.png'],      'Resolution', 150);
    exportgraphics(f3, [base '_evokedinduced.png'], 'Resolution', 150);
    exportgraphics(f4, [base '_bands.png'],         'Resolution', 150);
    exportgraphics(f5, [base '_topography.png'],    'Resolution', 150);
    exportgraphics(f6, [base '_individual.png'],    'Resolution', 150);
    fprintf('\nSaved %s.mat and six figures next to it.\n\n', base);
    if p.stats
        sf = fullfile(where, sprintf('clusterstat_tf_%s.mat', p.experiment));
        both = struct('stat', stat, 'prestimControl', ga.statPrestim);
        save(sf, '-struct', 'both');
        fprintf('Saved %s.\n\n', sf);
    end
else
    fprintf('\nNothing saved (params.save is false).\n\n');
end
end

% ===========================================================================
function tfmap(ax, t, f, Z, zl, cmap)
imagesc(ax, t, f, Z); axis(ax, 'xy');
set(ax, 'CLim', zl, 'Box', 'off', 'TickDir', 'out');
colormap(ax, cmap);
xline(ax, 0, 'Color', [0.2 0.2 0.2], 'LineWidth', 0.8);
end

function decorate(ax, ttl)
set(ax, 'Box', 'off', 'TickDir', 'out');
title(ax, ttl, 'FontWeight', 'normal', 'FontSize', 9);
xline(ax, 0, 'Color', [0.2 0.2 0.2], 'LineWidth', 0.8);
end

function shade(ax, t, m, se, col)
m = m(:)'; se = se(:)'; t = t(:)';
fill(ax, [t fliplr(t)], [m+se fliplr(m-se)], col, 'FaceAlpha', 0.2, ...
     'EdgeColor', 'none', 'HandleVisibility', 'off');
plot(ax, t, m, 'Color', col, 'LineWidth', 1.6);
end

function reportclusters(stat, pmin, alpha)
% What came out, in the words you may use about it.
out = {};
for side = {'posclusters', 'negclusters'}
    f = side{1};
    if ~isfield(stat, f) || isempty(stat.(f)), continue; end
    lblf = strrep(f, 'clusters', 'clusterslabelmat');
    for k = 1:numel(stat.(f))
        pv = stat.(f)(k).prob;
        if pv > 0.25, break; end            % the rest are not worth printing
        m  = stat.(lblf) == k;
        [~, fi, ti] = ind2sub(size(m), find(m));
        ci = find(any(any(m, 2), 3));
        out{end+1} = sprintf(['  %s cluster: summed t %8.1f,  p %s\n' ...
                              '      %d to %d ms,  %g to %g Hz,  %d channel(s): %s'], ...
            iff(strcmp(f,'posclusters'), 'positive', 'negative'), stat.(f)(k).clusterstat, ...
            pstring(pv, pmin), round(1000*stat.time(min(ti))), round(1000*stat.time(max(ti))), ...
            stat.freq(min(fi)), stat.freq(max(fi)), numel(ci), strjoin(stat.label(ci)', ' ')); %#ok<AGROW>
    end
end
fprintf('\n');
if isempty(out)
    fprintf('  No cluster came close. The two conditions do not differ by this test.\n\n');
    return
end
fprintf('%s\n', out{:});
best = min([arrayfun(@(c) c.prob, getfieldor(stat, 'posclusters')), ...
            arrayfun(@(c) c.prob, getfieldor(stat, 'negclusters')), Inf]);
fprintf('\n');
if best < alpha
    fprintf(['  The conditions differ (p %s). You may say THAT they differ.\n' ...
             '  You may NOT say the effect is in one band and not another, or when it\n' ...
             '  starts: the test found a difference somewhere in the whole block it\n' ...
             '  searched, and the edges of a cluster are not an estimate of anything.\n\n'], ...
            pstring(best, pmin));
else
    fprintf(['  Nothing survived (smallest p %s). That is not evidence that the\n' ...
             '  conditions are the same, only that this test could not tell them apart.\n\n'], ...
            pstring(best, pmin));
end
end

function best = smallestp(stat)
best = Inf;
for f = {'posclusters', 'negclusters'}
    if isfield(stat, f{1}) && ~isempty(stat.(f{1}))
        best = min(best, min(arrayfun(@(c) c.prob, stat.(f{1}))));
    end
end
end

function s = pstring(pv, pmin)
if pv <= pmin, s = sprintf('<= %.4f, the smallest this test can return', pmin);
else,          s = sprintf('= %.4f', pv); end
end

function c = getfieldor(s, f)
if isfield(s, f) && ~isempty(s.(f)), c = s.(f); else, c = struct('prob', {}); end
end

function r = iff(c, a, b)
if c, r = a; else, r = b; end
end

function c = diverging()
n = 128; a = linspace(0, 1, n)';
c = [[a a ones(n,1)]; [ones(n,1) flipud(a) flipud(a)]];
end

function restoreft(before)
global ft_default %#ok<GVMIS>
ft_default = before;
ft_info on; ft_notice on;
end
