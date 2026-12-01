function out = cpsy1197_timefreq_prepare(where, params)
% CPSY1197_TIMEFREQ_PREPARE  Wide epochs and per-participant time-frequency maps.
%
%   cpsy1197_timefreq_prepare('data')
%   cpsy1197_timefreq_prepare('data/12/12_N170_clean.mat')
%   cpsy1197_timefreq_prepare('data', struct('experiment', 'N170'))
%
% WHY THIS STEP EXISTS
%   Your cleaned data run from -0.2 to 0.8 s. That is plenty for an ERP and
%   not enough for a time-frequency map. To ask how much 4 Hz there is at
%   t = 0, the method has to look at about 0.6 s on either side of t = 0, and
%   to have a baseline before the stimulus it has to do the same at
%   t = -0.5 s, which reaches back to -1.1 s. Your epochs stop at -0.2 s.
%   So the recording is read again with wider epochs, -1.2 to 1.5 s.
%
%   Nothing is decided again. Your bad channels, your ICA components and
%   your kept trials are taken from the files you already have, and the same
%   trials come out. The script does not write your _clean.mat or your
%   _summary.mat: it passes params.save = false to the pipeline.
%
% WHAT IT DOES, PER RECORDING
%   1  Read  <id>_<exp>_clean.mat: your decisions, and which trials you kept
%   2  Re-run the pipeline with epochs -1.2 to 1.5 s and no new decisions
%   3  Keep exactly the trials you kept, matched by the sample of their event
%   4  Make the trial counts of the two conditions equal (see matchTrials)
%   5  Morlet wavelets -> total, induced and evoked power, per condition
%   6  Save  <id>_<exp>_tf.mat
%
% ICA IS NOT RE-DECIDED, AND NOT RE-GUESSED
%   The ICA runs on the continuous recording, before any epoching, so
%   widening the epochs cannot change the components. The seed is fixed at
%   42, so the run below finds the same components in the same order as your
%   run did, and component 3 is still the component you looked at.
%
% TIME
%   About 15 s per recording on a current laptop, nearly all of it the ICA.
%   One experiment, 35 or so recordings, is under 10 minutes. The script is
%   resumable: a recording that already has a _tf.mat is left alone.
%
% params (all optional)
%   experiment   'P3b', 'N170' or 'N400'. Default: every one it finds.
%   subjects     participant numbers, e.g. [2 3 7]. Default: all.
%   prestim      s before the event in the wide epoch. Default 1.2
%   poststim     s after.                             Default 1.5
%   foi          frequencies, Hz.          Default 4:1:25
%   toi          times to estimate, s.     Default -0.5:0.02:0.8
%   width        cycles in the wavelet.    Default 5
%   gwidth       length of the wavelet, in standard deviations. Default 3
%   matchTrials  true (default): take a random subsample of the larger
%                condition so that both have the same number of trials.
%                The P3b has about 35 targets and 155 standards, and power
%                estimated from 155 trials is less noisy than power
%                estimated from 35, which on its own would look like an
%                effect. Equal counts remove that. Seed 42, so everyone
%                gets the same subsample.
%   overwrite    true: redo recordings that already have a _tf.mat. Default false.
%   verbose      true: show everything the pipeline prints. Default false.
%
% OUT
%   out.files    the _tf.mat files written
%   out.skipped  recordings that could not be done, and why
%
% Next: cpsy1197_timefreq('data')
%
% See also CPSY1197_TIMEFREQ, CPSY1197_TIMEFREQ_TUTORIAL, CPSY1197_PREPROCESS

if nargin < 1, where  = 'data'; end
if nargin < 2, params = struct(); end
if isempty(which('ft_defaults'))
    error(['FieldTrip is not on your MATLAB path. Run addpath with your ' ...
           'FieldTrip folder, then cpsy1197_check.']);
end
checkpipeline();
global ft_default %#ok<GVMIS>
ftBefore  = ft_default;
ftRestore = onCleanup(@() restoreft(ftBefore)); %#ok<NASGU>
ft_default.showcallinfo = 'no';
ft_default.trackusage   = false;
ft_defaults;
ft_info off; ft_notice off;

p.experiment  = ft_getopt(params, 'experiment',  '');
p.subjects    = ft_getopt(params, 'subjects',    []);
p.prestim     = ft_getopt(params, 'prestim',     1.2);
p.poststim    = ft_getopt(params, 'poststim',    1.5);
p.foi         = ft_getopt(params, 'foi',         4:1:25);
p.toi         = ft_getopt(params, 'toi',         -0.5:0.02:0.8);
p.width       = ft_getopt(params, 'width',       5);
p.gwidth      = ft_getopt(params, 'gwidth',      3);
p.matchTrials = ft_getopt(params, 'matchTrials', true);
p.overwrite   = ft_getopt(params, 'overwrite',   false);
p.verbose     = ft_getopt(params, 'verbose',     false);
p.seed        = ft_getopt(params, 'seed',        42);

checkwindow(p);

%% ------------------------------------------------------------- THE FILES
files = findclean(where, p);
if isempty(files)
    error(['No *_clean.mat found in %s. Run the preprocessing first, or give ' ...
           'the folder that holds your participant folders.'], where);
end

fprintf('\n=== CPSY 1197 time-frequency, preparing ===\n');
fprintf('%d recording(s)\n', numel(files));
fprintf('Wide epoch %g to %g s; wavelets %g cycles, %g to %g Hz, estimated %g to %g s.\n', ...
        -p.prestim, p.poststim, p.width, min(p.foi), max(p.foi), min(p.toi), max(p.toi));
if p.matchTrials
    fprintf('Trial counts of the two conditions are made equal (seed %d).\n', p.seed);
end
fprintf('\n');

out.files   = {};
out.skipped = {};

for k = 1:numel(files)
    cleanFile = files{k};
    [fdir, fbase] = fileparts(cleanFile);
    base   = regexprep(fbase, '_clean$', '');
    tfFile = fullfile(fdir, [base '_tf.mat']);
    rawFile = fullfile(fdir, [base '.set']);

    fprintf('%-28s ', base);

    if exist(tfFile, 'file') && ~p.overwrite
        fprintf('already done\n');
        out.files{end+1} = tfFile; %#ok<AGROW>
        continue
    end
    if ~exist(rawFile, 'file')
        fprintf('NOT DONE: no %s next to the clean file\n', [base '.set']);
        out.skipped{end+1} = sprintf('%s: raw file missing', base); %#ok<AGROW>
        continue
    end

    t0 = tic;
    try
        tf = oneRecording(cleanFile, rawFile, p);
    catch ME
        % A guard trip means something wrote to a file this script must
        % never write. Stop the whole run: carrying on would do it again
        % to the next recording, and the next.
        if any(strcmp(ME.identifier, {'cpsy1197:timefreq:clobbered', ...
                                      'cpsy1197:timefreq:missing'}))
            fprintf('STOPPING.\n\n');
            rethrow(ME);
        end
        fprintf('FAILED: %s\n', ME.message);
        out.skipped{end+1} = sprintf('%s: %s', base, ME.message); %#ok<AGROW>
        continue
    end
    save(tfFile, '-struct', 'tf');
    d = dir(tfFile);
    fprintf('%s, %s  ->  %s (%.1f MB, %.0f s)\n', tf.experiment, ...
            trialline(tf), [base '_tf.mat'], d.bytes/1024^2, toc(t0));
    out.files{end+1} = tfFile; %#ok<AGROW>
end

fprintf('\n%d file(s) ready.\n', numel(out.files));
if ~isempty(out.skipped)
    fprintf('%d could not be done:\n', numel(out.skipped));
    fprintf('  %s\n', out.skipped{:});
end
if isfolder(where), nextArg = where; else, nextArg = 'data'; end
fprintf('Next:  cpsy1197_timefreq(''%s'')\n\n', nextArg);
end

% ===========================================================================
function tf = oneRecording(cleanFile, rawFile, p)
% Everything for one recording.

C = load(cleanFile);
if ~isfield(C, 'log') || ~isfield(C, 'data')
    error('%s does not look like a file the pipeline wrote.', cleanFile);
end
L = C.log;
if ~isfield(C.data, 'sampleinfo')
    error(['this clean file has no sampleinfo, so the trials you kept cannot be ' ...
           'matched. Run the preprocessing again to rewrite it.']);
end

% The sample of the event of every trial you kept. A trial starts prestim
% seconds before its event, so the event sits that many samples in.
fs       = C.data.fsample;
preNarrow = round(abs(L.epochWindow(1)) * fs);
keptEvent = C.data.sampleinfo(:,1) + preNarrow;
nKept     = numel(keptEvent);

% Nothing to re-epoch if the cleaning left no trials. Checked here, before
% the pipeline is re-run, so a dead recording costs no time.
if nKept == 0
    error(['this recording has no trials left at all: the preprocessing kept 0 of ' ...
           '%d. There is nothing to make a map from. Check the run that produced ' ...
           '%s -- a 100%% rejection usually means every trial was marked by hand, ' ...
           'or the recording was unusable.'], L.nTrialsInitial, cleanFile);
end

% ---- re-run the pipeline, wide, with your decisions and no new ones -------
pars = struct();
pars.interactive  = false;
pars.visualCheck  = false;
pars.save         = false;          % never touch _clean.mat or _summary.mat
pars.badChannels  = L.badChannels;
pars.removeComps  = L.icaRemoved;
pars.badTrials    = [];             % the kept trials are matched below instead
pars.thrPeak2Peak = Inf;            % the rule already ran, in your own run
pars.prestim      = p.prestim;
pars.poststim     = p.poststim;
pars.baseline     = L.baselineWindow;

% A belt as well as braces. params.save = false is what stops the pipeline
% writing, but these files are what you are graded on, so their size and
% timestamp are recorded here and checked again below. If anything did
% touch them, this stops at once rather than letting the run continue over
% data you need.
[fdir, fbase] = fileparts(cleanFile);
guard = guardfiles(fdir, regexprep(fbase, '_clean$', ''));

if p.verbose
    R = cpsy1197_preprocess(rawFile, pars);
else
    [~, R] = evalc('cpsy1197_preprocess(rawFile, pars)');
end
checkguard(guard);
W = R.data;

% ---- keep exactly the trials you kept -------------------------------------
preWide  = round(p.prestim * W.fsample);
wideEvent = W.sampleinfo(:,1) + preWide;
[tfpresent, idx] = ismember(keptEvent, wideEvent);
if ~any(tfpresent)
    error(['none of your %d kept trials could be found in the wider epoching. ' ...
           'The event samples do not line up, which should not happen when the ' ...
           'clean file and the raw file belong together. Check that %s really is ' ...
           'the recording %s was made from.'], nKept, rawFile, cleanFile);
end
cfg = []; cfg.trials = idx(tfpresent);
W   = ft_selectdata(cfg, W);
nLost = nKept - sum(tfpresent);

% ---- the two conditions of this experiment's contrast ---------------------
% The N170 recording also contains scrambled faces and scrambled cars, which
% nothing in this course uses: ERP CORE's N170 is faces minus cars, and
% cpsy1197_average_within measures exactly that. So only the two conditions
% of the contrast are kept here. Computing the other two would double the
% time and the file size for a comparison nobody makes.
conds = contrastof(L.experiment);
codes = L.params.conditions;
for c = 1:numel(conds)
    if ~isfield(codes, conds{c})
        error('this recording has no condition called %s.', conds{c});
    end
end
sel = struct();
for c = 1:numel(conds)
    sel.(conds{c}) = find(ismember(W.trialinfo(:,1), codes.(conds{c})));
end

% ---- equal trial counts ---------------------------------------------------
matched = false;
n = cellfun(@(c) numel(sel.(c)), conds);
if p.matchTrials && min(n) > 0 && min(n) < max(n)
    rngBefore = rng; rng(p.seed, 'twister');
    nUse = min(n);
    for c = 1:numel(conds)
        s = sel.(conds{c});
        if numel(s) > nUse, sel.(conds{c}) = sort(s(randperm(numel(s), nUse))); end
    end
    rng(rngBefore);
    matched = true;
end

% ---- the EEG channels, no EOG ---------------------------------------------
eegChans = setdiff(W.label, {'HEOG_left','HEOG_right','VEOG_lower'}, 'stable');

% ---- power ----------------------------------------------------------------
tf = struct();
tf.experiment  = L.experiment;
tf.conditions  = conds;
tf.total       = struct();
tf.induced     = struct();
tf.evoked      = struct();
tf.nTrials     = struct();
for c = 1:numel(conds)
    cn  = conds{c};
    idc = sel.(cn);
    if isempty(idc)
        error('condition %s has no trials left.', cn);
    end
    cfg = []; cfg.trials = idc;
    D   = ft_selectdata(cfg, W);

    % total: power of every trial, then averaged. Everything time-locked or not.
    tf.total.(cn)   = wavelets(D, eegChans, p);

    % evoked: power of the average. Only what is time-locked AND phase-locked.
    A = D; erp = mean(cat(3, D.trial{:}), 3);
    A.trial = {erp}; A.time = D.time(1);
    if isfield(A, 'sampleinfo'), A.sampleinfo = D.sampleinfo(1,:); end
    if isfield(A, 'trialinfo'),  A.trialinfo  = D.trialinfo(1,:);  end
    tf.evoked.(cn)  = wavelets(A, eegChans, p);

    % induced: the average taken out of every trial first, then power.
    I = D;
    for t = 1:numel(I.trial), I.trial{t} = I.trial{t} - erp; end
    tf.induced.(cn) = wavelets(I, eegChans, p);

    tf.nTrials.(cn) = numel(idc);
end

tf.params = p;
tf.prep   = struct('cleanFile', cleanFile, 'rawFile', rawFile, ...
                   'nKeptNarrow', nKept, 'nLostToWideEpoch', nLost, ...
                   'trialsMatched', matched, 'epochWindow', [-p.prestim p.poststim], ...
                   'badChannels', {L.badChannels}, 'icaRemoved', L.icaRemoved, ...
                   'written', datetime('now'));
tf.log    = L;
end

% ===========================================================================
function F = wavelets(D, chans, p)
% One call to ft_freqanalysis, the same settings everywhere, trimmed to what
% is worth keeping.
cfg            = [];
cfg.method     = 'wavelet';     % Morlet: a sinusoid inside a Gaussian
cfg.output     = 'pow';
cfg.channel    = chans;
cfg.width      = p.width;
cfg.gwidth     = p.gwidth;
cfg.foi        = p.foi;
cfg.toi        = p.toi;
cfg.pad        = 'nextpow2';
cfg.keeptrials = 'no';
cfg.feedback   = 'no';
% ft_freqanalysis says "output time-bins are different from input time-bins"
% for every trial: cfg.toi asks for a point every 20 ms and the recording has
% a sample every 3.9 ms, so each point is moved to the nearest sample, by at
% most 2 ms. That is harmless and there is one line per trial, so it is off.
ft_warning off
F = ft_freqanalysis(cfg, D);
ft_warning on
F.powspctrm = single(F.powspctrm);
F = rmfield(F, intersect(fieldnames(F), {'cfg'}));
end

% ===========================================================================
function checkwindow(p)
% The wide epoch has to be long enough for the longest wavelet at the
% furthest time point, or the edges of the map are padding, not data.
sigma = p.width ./ (2 * pi * min(p.foi));       % s, the Gaussian's sd
half  = p.gwidth * sigma;                        % s, half the wavelet
need  = [min(p.toi) - half, max(p.toi) + half];
have  = [-p.prestim, p.poststim];
if need(1) < have(1) || need(2) > have(2)
    error('cpsy1197:timefreq:tooshort', ...
          ['The epoch %g to %g s is too short. At %g Hz a %g-cycle wavelet is ' ...
           '%.2f s long, so estimating %g to %g s needs data from %.2f to %.2f s. ' ...
           'Widen prestim and poststim, or raise the lowest frequency.'], ...
          have(1), have(2), min(p.foi), p.width, 2*half, ...
          min(p.toi), max(p.toi), need(1), need(2));
end
end

% ===========================================================================
function files = findclean(where, p)
if ~isfolder(where)
    if exist(where, 'file'), files = {where}; else, files = {}; end
    return
end
d = dir(fullfile(where, '**', '*_clean.mat'));
files = arrayfun(@(x) fullfile(x.folder, x.name), d, 'UniformOutput', false);
if ~isempty(p.experiment)
    tag = exptag(p.experiment);
    files = files(~cellfun(@isempty, regexpi(files, ['_' tag '_clean\.mat$'], 'once')));
end
if ~isempty(p.subjects)
    want = arrayfun(@(n) sprintf('%d', n), p.subjects(:)', 'UniformOutput', false);
    keep = false(size(files));
    for k = 1:numel(files)
        [~, b] = fileparts(files{k});
        id = regexp(b, '^(\d+)_', 'tokens', 'once');
        keep(k) = ~isempty(id) && ismember(id{1}, want);
    end
    files = files(keep);
end
files = sort(files);
end

function checkpipeline()
% Refuse to run against a cpsy1197_preprocess that predates params.save.
%
% This script re-runs the pipeline and relies on params.save = false to stop
% it writing anything. An older cpsy1197_preprocess has no such option: it
% saves unconditionally, so it would overwrite the _clean.mat and
% _summary.mat this script exists to leave alone, with data cut to a
% different epoch and with no trial rejection applied. The check has to
% happen here, before the first recording, because afterwards the damage is
% already done.
pf = which('cpsy1197_preprocess');
if isempty(pf)
    error(['cpsy1197_preprocess is not on your MATLAB path. cd into the folder ' ...
           'that holds the course scripts and try again.']);
end
if isempty(regexp(fileread(pf), 'ft_getopt\(params,\s*''save''', 'once'))
    error('cpsy1197:timefreq:oldpipeline', ...
          ['Your copy of cpsy1197_preprocess.m is too old for this script, and\n' ...
           'running it would overwrite your cleaned data.\n\n' ...
           '    %s\n\n' ...
           'That version always writes _clean.mat and _summary.mat when it\n' ...
           'finishes. This script needs the newer one, which takes params.save\n' ...
           'and can be told not to.\n\n' ...
           'Update the whole course folder and run this again:\n' ...
           '    git pull\n\n' ...
           'Nothing has been touched.'], pf);
end
end

function g = guardfiles(fdir, base)
% Size of the files this script must never write, recorded so it can be
% checked again at the end.
%
% Size only, deliberately. This used to record the modification time as
% well, which turned out to be useless as a tripwire: Dropbox, OneDrive,
% iCloud Drive and Google Drive all rewrite a file's timestamp when they
% re-sync or re-download it, even though nobody edited it. Students whose
% data folder was in one of those saw the run stop with a message saying
% their cleaned data had been changed, when nothing had. A rewrite that
% actually mattered would change the size.
names = {[base '_clean.mat'], [base '_summary.mat'], [base '_erp.mat']};
g = struct('file', {}, 'bytes', {});
for k = 1:numel(names)
    f = fullfile(fdir, names{k});
    d = dir(f);
    if isempty(d), continue; end
    g(end+1) = struct('file', f, 'bytes', d.bytes); %#ok<AGROW>
end
end

function checkguard(g)
for k = 1:numel(g)
    d = dir(g(k).file);

    % A file sitting in a synced folder can be invisible for a moment while
    % the sync client is busy with it. Ask again before believing it is gone.
    tries = 0;
    while isempty(d) && tries < 3
        pause(0.5);
        d = dir(g(k).file);
        tries = tries + 1;
    end

    if isempty(d)
        error('cpsy1197:timefreq:missing', ...
              ['%s is not there any more.\n' ...
               'This script never deletes it, so something outside MATLAB moved it. ' ...
               'If your data folder is in Dropbox, OneDrive or iCloud, let it finish ' ...
               'syncing and run this again.'], g(k).file);
    end

    if d.bytes ~= g(k).bytes
        error('cpsy1197:timefreq:clobbered', ...
              ['%s changed size while this ran: %d bytes before, %d after.\n' ...
               'It should not have. Stopping now so that nothing else is touched. ' ...
               'Tell the instructor: this is a bug in cpsy1197_timefreq_prepare, ' ...
               'not something you did.'], g(k).file, g(k).bytes, d.bytes);
    end
end
end

function conds = contrastof(experiment)
% The two conditions each experiment compares. The same table as
% cpsy1197_average_within, so the ERP and the time-frequency map are about
% the same contrast.
switch experiment
    case 'P3b',  conds = {'target',    'standard'};
    case 'N170', conds = {'faces',     'cars'};
    case 'N400', conds = {'unrelated', 'related'};
    otherwise,   error('unknown experiment "%s".', experiment);
end
end

function tag = exptag(name)
switch upper(name)
    case {'P3B', 'P3'}, tag = 'P3';
    case 'N170',        tag = 'N170';
    case 'N400',        tag = 'N400';
    otherwise, error('experiment must be P3b, N170 or N400, not "%s".', name);
end
end

function s = trialline(tf)
c = tf.conditions;
s = strjoin(arrayfun(@(k) sprintf('%s %d', c{k}, tf.nTrials.(c{k})), ...
            1:numel(c), 'UniformOutput', false), ', ');
if tf.prep.nLostToWideEpoch > 0
    s = sprintf('%s (%d lost to the wider epoch)', s, tf.prep.nLostToWideEpoch);
end
end

function restoreft(before)
global ft_default %#ok<GVMIS>
ft_default = before;
ft_info on; ft_notice on; ft_warning on;
end
