% BMsim_Run_All_Complete
%
% Complete BMsim challenge runner for cases 1-8.
%
% What this script does:
%   1. Reads the official BMsim local case folders case_1 ... case_8.
%   2. Reads YAML pool definitions and RF pulse CSV files where needed.
%   3. Runs the original ParametricStudy-style n-pool Bloch-McConnell solver.
%   4. Saves participant-style raw z-spectrum values, keeping the exact
%      simulated -300 ppm M0 decimal instead of forcing it to 1.
%   5. Also saves the M0-normalized z-spectrum as a reference sheet.
%   6. Computes MTRasym using Z(-offset) - Z(+offset).
%   7. Saves z-spectrum and MTRasym values, offsets, and summary to Excel.
%   8. Saves clean z-spectrum and MTRasym figures as PNG and MATLAB FIG files.
%   9. If the official public participant spreadsheet has been downloaded,
%      also saves participant-comparison figures and RMSE summary sheets.
%
% Expected folder:
%   Run this file from:
%   C:\Users\sweeq\OneDrive\Documents\BMsim\CEST MRI matlab\Simu_challenge
%
% Required local inputs:
%   case_1/ ... case_8/ folders with YAML, seq, and rf_pulse.csv files.
%
% Optional comparison input:
%   ../../BMsim_challenge_official/BMsim_official_participant_results.xlsx

clear; clc; close all;

%% Challenge constants
B0_T = 3.0;
gamma_MHz_T = 42.5764;
gamma_rad_per_uT_s = gamma_MHz_T * 2 * pi;
post_prep_delay_s = 0.0065;

scriptPath = mfilename('fullpath');
if isempty(scriptPath)
    scriptDir = pwd;
else
    scriptDir = fileparts(scriptPath);
end
workspaceRoot = fileparts(fileparts(scriptDir));
officialParticipantFile = fullfile( ...
    workspaceRoot, ...
    'BMsim_challenge_official', ...
    'BMsim_official_participant_results.xlsx');

outputExcel = fullfile(scriptDir, 'BMsim_Complete_Results.xlsx');
zSpectrumPng = fullfile(scriptDir, 'BMsim_Complete_ZSpectra.png');
zSpectrumFig = fullfile(scriptDir, 'BMsim_Complete_ZSpectra.fig');
mtrAsymPng = fullfile(scriptDir, 'BMsim_Complete_MTRasym.png');
mtrAsymFig = fullfile(scriptDir, 'BMsim_Complete_MTRasym.fig');
comparisonPng = fullfile(scriptDir, 'BMsim_Complete_Comparison_vs_Participants.png');
comparisonFig = fullfile(scriptDir, 'BMsim_Complete_Comparison_vs_Participants.fig');
mtrComparisonPng = fullfile(scriptDir, 'BMsim_Complete_MTRasym_vs_Participants.png');
mtrComparisonFig = fullfile(scriptDir, 'BMsim_Complete_MTRasym_vs_Participants.fig');

fprintf('BMsim complete runner started.\n');
fprintf('Working folder: %s\n', scriptDir);

%% Run all cases
allZ = cell(1, 8);
allZNormalized = cell(1, 8);
allOffsetsPpm = cell(1, 8);
allMTRasym = cell(1, 8);
allMTRasymOffsetsPpm = cell(1, 8);
caseSummary = table( ...
    'Size', [8, 9], ...
    'VariableTypes', {'double', 'double', 'double', 'double', 'double', 'double', 'double', 'double', 'string'}, ...
    'VariableNames', {'Case', 'Pools', 'PointsIncludingM0', 'M0_at_minus300ppm', 'MinZ', 'MaxZ', 'MTRasymPoints', 'PrepDurationWithDelay_s', 'YamlPath'});

for caseIdx = 1:8
    caseFolder = fullfile(scriptDir, sprintf('case_%d', caseIdx));
    fprintf('\n=======================================\n');
    fprintf('Running BMsim case %d\n', caseIdx);

    if ~isfolder(caseFolder)
        error('Required case folder not found: %s', caseFolder);
    end

    yamlPath = firstFile(caseFolder, '*.yaml');
    poolData = readBmsimYaml(yamlPath);
    [TRelax_s, poolFractions, exchangeRates_Hz, poolOffsets_rad_s] = ...
        buildPoolArrays(poolData, B0_T, gamma_rad_per_uT_s);
    [W1_rad_s, time_s, offsets_ppm] = ...
        buildCaseSequence(caseIdx, caseFolder, gamma_rad_per_uT_s, post_prep_delay_s);

    T_solver = [TRelax_s, time_s(end)];
    saturationOffsets_rad_s = offsets_ppm * B0_T * gamma_rad_per_uT_s;

    fprintf('  Pools: %d\n', numel(poolFractions));
    fprintf('  Points including M0: %d\n', numel(offsets_ppm));
    fprintf('  Preparation duration including final delay: %.6f s\n', time_s(end));

    Mz = BlochMcConnellOriginalSolver( ...
        T_solver, ...
        poolOffsets_rad_s, ...
        poolFractions, ...
        exchangeRates_Hz, ...
        saturationOffsets_rad_s, ...
        W1_rad_s, ...
        time_s, ...
        '2D');

    Z = Mz(:);
    ZNormalized = Z ./ Z(1);
    [mtrOffsets_ppm, mtrAsym] = calculateMTRasym(offsets_ppm(:), Z);

    allZ{caseIdx} = Z(:);
    allZNormalized{caseIdx} = ZNormalized(:);
    allOffsetsPpm{caseIdx} = offsets_ppm(:);
    allMTRasym{caseIdx} = mtrAsym(:);
    allMTRasymOffsetsPpm{caseIdx} = mtrOffsets_ppm(:);

    caseSummary.Case(caseIdx) = caseIdx;
    caseSummary.Pools(caseIdx) = numel(poolFractions);
    caseSummary.PointsIncludingM0(caseIdx) = numel(offsets_ppm);
    caseSummary.M0_at_minus300ppm(caseIdx) = Z(1);
    caseSummary.MinZ(caseIdx) = min(Z);
    caseSummary.MaxZ(caseIdx) = max(Z);
    caseSummary.MTRasymPoints(caseIdx) = numel(mtrOffsets_ppm);
    caseSummary.PrepDurationWithDelay_s(caseIdx) = time_s(end);
    caseSummary.YamlPath(caseIdx) = string(yamlPath);
end

%% Save Excel workbook
if isfile(outputExcel)
    delete(outputExcel);
end

caseNames = compose('Case_%d', 1:8);
maxLen = max(cellfun(@numel, allZ));
zMatrix = NaN(maxLen, 8);
zNormalizedMatrix = NaN(maxLen, 8);
offsetMatrix = NaN(maxLen, 8);
mtrMaxLen = max(cellfun(@numel, allMTRasym));
mtrMatrix = NaN(mtrMaxLen, 8);
mtrOffsetMatrix = NaN(mtrMaxLen, 8);

for caseIdx = 1:8
    n = numel(allZ{caseIdx});
    zMatrix(1:n, caseIdx) = allZ{caseIdx};
    zNormalizedMatrix(1:n, caseIdx) = allZNormalized{caseIdx};
    offsetMatrix(1:n, caseIdx) = allOffsetsPpm{caseIdx};

    nMtr = numel(allMTRasym{caseIdx});
    mtrMatrix(1:nMtr, caseIdx) = allMTRasym{caseIdx};
    mtrOffsetMatrix(1:nMtr, caseIdx) = allMTRasymOffsetsPpm{caseIdx};
end

zTable = array2table(zMatrix, 'VariableNames', caseNames);
zNormalizedTable = array2table(zNormalizedMatrix, 'VariableNames', caseNames);
offsetTable = array2table(offsetMatrix, 'VariableNames', caseNames);
mtrTable = array2table(mtrMatrix, 'VariableNames', caseNames);
mtrOffsetTable = array2table(mtrOffsetMatrix, 'VariableNames', caseNames);

writetable(zTable, outputExcel, 'Sheet', 'Z_results');
writetable(zNormalizedTable, outputExcel, 'Sheet', 'Z_normalized_by_M0');
writetable(offsetTable, outputExcel, 'Sheet', 'Offsets_ppm');
writetable(mtrTable, outputExcel, 'Sheet', 'MTRasym_results');
writetable(mtrOffsetTable, outputExcel, 'Sheet', 'MTRasym_offsets_ppm');
writetable(caseSummary, outputExcel, 'Sheet', 'Run_summary');

fprintf('\nSaved Excel workbook:\n%s\n', outputExcel);

%% Render simulation-only z-spectrum figure
fig = figure('Name', 'BMsim Complete Z Spectra', 'Color', 'w', 'Position', [40 40 2200 1700]);
tl = tiledlayout(fig, 4, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

for caseIdx = 1:8
    ax = nexttile(tl);
    offsets_ppm = allOffsetsPpm{caseIdx};
    Z = allZ{caseIdx};

    plot(ax, offsets_ppm(2:end), Z(2:end), '-', ...
        'Color', [0.00 0.32 0.74], ...
        'LineWidth', 2.4);
    formatSpectrumAxes(ax, caseIdx);
    title(ax, sprintf('Case %d', caseIdx), 'Color', 'k', 'FontWeight', 'bold', 'FontSize', 16);
end

title(tl, 'BMsim complete run: raw z-spectra with exact M0 point', ...
    'Color', 'k', 'FontWeight', 'bold', 'FontSize', 22);
exportgraphics(fig, zSpectrumPng, 'Resolution', 250, 'BackgroundColor', 'white');
savefig(fig, zSpectrumFig);
close(fig);

fprintf('Saved z-spectrum figure:\n%s\n%s\n', zSpectrumPng, zSpectrumFig);

%% Render simulation-only MTRasym figure
fig = figure('Name', 'BMsim Complete MTRasym', 'Color', 'w', 'Position', [40 40 2200 1700]);
tl = tiledlayout(fig, 4, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

for caseIdx = 1:8
    ax = nexttile(tl);
    plot(ax, allMTRasymOffsetsPpm{caseIdx}, allMTRasym{caseIdx}, '-', ...
        'Color', [0.00 0.32 0.74], ...
        'LineWidth', 2.4);
    formatMTRasymAxes(ax, allMTRasymOffsetsPpm{caseIdx});
    title(ax, sprintf('Case %d', caseIdx), 'Color', 'k', 'FontWeight', 'bold', 'FontSize', 16);
end

title(tl, 'BMsim complete run: MTRasym = Z(-offset) - Z(+offset)', ...
    'Color', 'k', 'FontWeight', 'bold', 'FontSize', 22);
exportgraphics(fig, mtrAsymPng, 'Resolution', 250, 'BackgroundColor', 'white');
savefig(fig, mtrAsymFig);
close(fig);

fprintf('Saved MTRasym figure:\n%s\n%s\n', mtrAsymPng, mtrAsymFig);

%% Optional official participant comparison
if isfile(officialParticipantFile)
    fprintf('\nOfficial participant spreadsheet found. Rendering comparison figures.\n');
    comparisonSummary = table( ...
        'Size', [8, 12], ...
        'VariableTypes', {'double', 'double', 'double', 'double', 'string', 'double', 'double', 'double', 'double', 'string', 'double', 'string'}, ...
        'VariableNames', {'Case', 'ParticipantColumns', 'Z_RMSE_vs_Median', 'Z_MAE_vs_Median', 'Z_ClosestParticipant', 'Z_ClosestParticipant_RMSE', 'MTRasymPoints', 'MTRasym_RMSE_vs_Median', 'MTRasym_MAE_vs_Median', 'MTRasym_ClosestParticipant', 'MTRasym_ClosestParticipant_RMSE', 'MTRasymConvention'});

    fig = figure('Name', 'BMsim Comparison vs Participants', 'Color', 'w', 'Position', [40 40 2200 1700]);
    tl = tiledlayout(fig, 4, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

    for caseIdx = 1:8
        [participantOffsets, participantData, participantNames] = ...
            readParticipantCase(officialParticipantFile, caseIdx);

        [x, y, participantData] = alignByCommonOffsets( ...
            allOffsetsPpm{caseIdx}, ...
            allZ{caseIdx}, ...
            participantOffsets, ...
            participantData);
        y = y(:, 1);

        yMedian = median(participantData, 2, 'omitnan');
        yQ10 = prctile(participantData, 10, 2);
        yQ90 = prctile(participantData, 90, 2);
        zRmseToMedian = sqrt(mean((y - yMedian).^2, 'omitnan'));
        zMaeToMedian = mean(abs(y - yMedian), 'omitnan');

        zParticipantRmse = sqrt(mean((participantData - y).^2, 1, 'omitnan'));
        [zClosestRmse, zClosestIdx] = min(zParticipantRmse);

        [participantMtrOffsets, participantMtrData] = calculateMTRasym(x, participantData);
        [mtrX, mtrY, participantMtrData] = alignByCommonOffsets( ...
            allMTRasymOffsetsPpm{caseIdx}, ...
            allMTRasym{caseIdx}, ...
            participantMtrOffsets, ...
            participantMtrData);
        mtrY = mtrY(:, 1);

        mtrMedian = median(participantMtrData, 2, 'omitnan');
        mtrRmseToMedian = sqrt(mean((mtrY - mtrMedian).^2, 'omitnan'));
        mtrMaeToMedian = mean(abs(mtrY - mtrMedian), 'omitnan');

        mtrParticipantRmse = sqrt(mean((participantMtrData - mtrY).^2, 1, 'omitnan'));
        [mtrClosestRmse, mtrClosestIdx] = min(mtrParticipantRmse);

        comparisonSummary.Case(caseIdx) = caseIdx;
        comparisonSummary.ParticipantColumns(caseIdx) = size(participantData, 2);
        comparisonSummary.Z_RMSE_vs_Median(caseIdx) = zRmseToMedian;
        comparisonSummary.Z_MAE_vs_Median(caseIdx) = zMaeToMedian;
        comparisonSummary.Z_ClosestParticipant(caseIdx) = string(participantNames(zClosestIdx));
        comparisonSummary.Z_ClosestParticipant_RMSE(caseIdx) = zClosestRmse;
        comparisonSummary.MTRasymPoints(caseIdx) = numel(mtrX);
        comparisonSummary.MTRasym_RMSE_vs_Median(caseIdx) = mtrRmseToMedian;
        comparisonSummary.MTRasym_MAE_vs_Median(caseIdx) = mtrMaeToMedian;
        comparisonSummary.MTRasym_ClosestParticipant(caseIdx) = string(participantNames(mtrClosestIdx));
        comparisonSummary.MTRasym_ClosestParticipant_RMSE(caseIdx) = mtrClosestRmse;
        comparisonSummary.MTRasymConvention(caseIdx) = "Z(-offset) - Z(+offset)";

        plotMask = x > -299;
        xp = x(plotMask);
        ax = nexttile(tl);
        hold(ax, 'on');

        fill(ax, [xp; flipud(xp)], [yQ10(plotMask); flipud(yQ90(plotMask))], ...
            [0.86 0.90 0.95], ...
            'EdgeColor', 'none', ...
            'FaceAlpha', 0.85, ...
            'DisplayName', 'Participants 10-90%');
        plot(ax, xp, yMedian(plotMask), '-', ...
            'Color', [0.05 0.05 0.05], ...
            'LineWidth', 2.4, ...
            'DisplayName', 'Participant median');
        plot(ax, xp, y(plotMask), '-', ...
            'Color', [0.00 0.32 0.74], ...
            'LineWidth', 2.4, ...
            'DisplayName', 'Complete runner result');

        formatSpectrumAxes(ax, caseIdx);
        title(ax, sprintf('Case %d', caseIdx), 'Color', 'k', 'FontWeight', 'bold', 'FontSize', 16);

        if caseIdx == 1
            lgd = legend(ax, 'Location', 'southwest');
            lgd.Color = 'w';
            lgd.TextColor = 'k';
            lgd.EdgeColor = [0.45 0.45 0.45];
            lgd.FontSize = 11;
        end
        hold(ax, 'off');
    end

    title(tl, 'BMsim complete run vs official participant spreadsheet', ...
        'Color', 'k', 'FontWeight', 'bold', 'FontSize', 22);

    exportgraphics(fig, comparisonPng, 'Resolution', 250, 'BackgroundColor', 'white');
    savefig(fig, comparisonFig);
    close(fig);

    fig = figure('Name', 'BMsim MTRasym Comparison vs Participants', 'Color', 'w', 'Position', [40 40 2200 1700]);
    tl = tiledlayout(fig, 4, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

    for caseIdx = 1:8
        [participantOffsets, participantData, ~] = ...
            readParticipantCase(officialParticipantFile, caseIdx);
        [participantMtrOffsets, participantMtrData] = calculateMTRasym(participantOffsets, participantData);
        [mtrX, mtrY, participantMtrData] = alignByCommonOffsets( ...
            allMTRasymOffsetsPpm{caseIdx}, ...
            allMTRasym{caseIdx}, ...
            participantMtrOffsets, ...
            participantMtrData);
        mtrY = mtrY(:, 1);

        mtrMedian = median(participantMtrData, 2, 'omitnan');
        mtrQ10 = prctile(participantMtrData, 10, 2);
        mtrQ90 = prctile(participantMtrData, 90, 2);

        ax = nexttile(tl);
        hold(ax, 'on');
        fill(ax, [mtrX; flipud(mtrX)], [mtrQ10; flipud(mtrQ90)], ...
            [0.86 0.90 0.95], ...
            'EdgeColor', 'none', ...
            'FaceAlpha', 0.85, ...
            'DisplayName', 'Participants 10-90%');
        plot(ax, mtrX, mtrMedian, '-', ...
            'Color', [0.05 0.05 0.05], ...
            'LineWidth', 2.4, ...
            'DisplayName', 'Participant median');
        plot(ax, mtrX, mtrY, '-', ...
            'Color', [0.00 0.32 0.74], ...
            'LineWidth', 2.4, ...
            'DisplayName', 'Complete runner result');

        formatMTRasymAxes(ax, mtrX);
        title(ax, sprintf('Case %d', caseIdx), 'Color', 'k', 'FontWeight', 'bold', 'FontSize', 16);

        if caseIdx == 1
            lgd = legend(ax, 'Location', 'best');
            lgd.Color = 'w';
            lgd.TextColor = 'k';
            lgd.EdgeColor = [0.45 0.45 0.45];
            lgd.FontSize = 11;
        end
        hold(ax, 'off');
    end

    title(tl, 'BMsim MTRasym comparison vs official participant spreadsheet', ...
        'Color', 'k', 'FontWeight', 'bold', 'FontSize', 22);

    exportgraphics(fig, mtrComparisonPng, 'Resolution', 250, 'BackgroundColor', 'white');
    savefig(fig, mtrComparisonFig);
    close(fig);

    writetable(comparisonSummary, outputExcel, 'Sheet', 'Participant_comparison');

    fprintf('Saved comparison figure:\n%s\n%s\n', comparisonPng, comparisonFig);
    fprintf('Saved MTRasym comparison figure:\n%s\n%s\n', mtrComparisonPng, mtrComparisonFig);
    fprintf('Saved z-spectrum and MTRasym participant comparison sheet to Excel workbook.\n');
else
    fprintf('\nOfficial participant spreadsheet not found, so comparison figure was skipped.\n');
    fprintf('Expected optional file:\n%s\n', officialParticipantFile);
end

fprintf('\nBMsim complete runner finished.\n');

%% Local functions
function formatSpectrumAxes(ax, caseIdx)
    ax.XDir = 'reverse';
    ax.Color = 'w';
    ax.XColor = [0 0 0];
    ax.YColor = [0 0 0];
    ax.GridColor = [0.72 0.72 0.72];
    ax.GridAlpha = 0.45;
    ax.FontSize = 13;
    ax.LineWidth = 1;
    grid(ax, 'on');
    box(ax, 'on');
    xlabel(ax, 'Frequency Offset (ppm)', 'Color', 'k', 'FontSize', 13);
    ylabel(ax, 'Z', 'Color', 'k', 'FontSize', 13);

    if caseIdx == 6 || caseIdx == 8
        ylim(ax, [-0.85 1.08]);
    else
        ylim(ax, [-0.20 1.08]);
    end
end

function formatMTRasymAxes(ax, offsets_ppm)
    ax.XDir = 'reverse';
    ax.Color = 'w';
    ax.XColor = [0 0 0];
    ax.YColor = [0 0 0];
    ax.GridColor = [0.72 0.72 0.72];
    ax.GridAlpha = 0.45;
    ax.FontSize = 13;
    ax.LineWidth = 1;
    grid(ax, 'on');
    box(ax, 'on');
    xlabel(ax, 'Positive Frequency Offset (ppm)', 'Color', 'k', 'FontSize', 13);
    ylabel(ax, 'MTRasym', 'Color', 'k', 'FontSize', 13);

    offsets_ppm = offsets_ppm(:);
    if ~isempty(offsets_ppm)
        xlim(ax, [min(offsets_ppm), max(offsets_ppm)]);
    end

    yline(ax, 0, '-', ...
        'Color', [0.35 0.35 0.35], ...
        'LineWidth', 1, ...
        'HandleVisibility', 'off');
end

function [positiveOffsets_ppm, mtrAsym] = calculateMTRasym(offsets_ppm, data)
    offsets_ppm = offsets_ppm(:);
    if isvector(data)
        data = data(:);
    end

    if size(data, 1) ~= numel(offsets_ppm)
        error('MTRasym input data must have one row per offset.');
    end

    tol = 1e-6;
    positiveOffsets_ppm = unique(offsets_ppm(offsets_ppm > tol), 'stable');
    mtrAsym = NaN(numel(positiveOffsets_ppm), size(data, 2));
    validRows = false(numel(positiveOffsets_ppm), 1);

    for offsetIdx = 1:numel(positiveOffsets_ppm)
        positiveOffset = positiveOffsets_ppm(offsetIdx);
        [positiveDelta, positiveIdx] = min(abs(offsets_ppm - positiveOffset));
        [negativeDelta, negativeIdx] = min(abs(offsets_ppm + positiveOffset));

        if positiveDelta <= tol && negativeDelta <= tol
            mtrAsym(offsetIdx, :) = data(negativeIdx, :) - data(positiveIdx, :);
            validRows(offsetIdx) = true;
        end
    end

    positiveOffsets_ppm = positiveOffsets_ppm(validRows);
    mtrAsym = mtrAsym(validRows, :);
end

function [commonOffsets, dataAAligned, dataBAligned] = alignByCommonOffsets(offsetsA, dataA, offsetsB, dataB)
    offsetsA = offsetsA(:);
    offsetsB = offsetsB(:);

    if isvector(dataA)
        dataA = dataA(:);
    end
    if isvector(dataB)
        dataB = dataB(:);
    end

    if size(dataA, 1) ~= numel(offsetsA) || size(dataB, 1) ~= numel(offsetsB)
        error('Aligned data must have one row per offset.');
    end

    tol = 1e-6;
    keepA = false(numel(offsetsA), 1);
    matchB = zeros(numel(offsetsA), 1);

    for rowIdx = 1:numel(offsetsA)
        [offsetDelta, matchedIdx] = min(abs(offsetsB - offsetsA(rowIdx)));
        if offsetDelta <= tol
            keepA(rowIdx) = true;
            matchB(rowIdx) = matchedIdx;
        end
    end

    rowsA = find(keepA);
    rowsB = matchB(rowsA);

    commonOffsets = offsetsA(rowsA);
    dataAAligned = dataA(rowsA, :);
    dataBAligned = dataB(rowsB, :);
end

function filePath = firstFile(folder, pattern)
    files = dir(fullfile(folder, pattern));
    if isempty(files)
        error('No file matching %s found in %s', pattern, folder);
    end
    filePath = fullfile(folder, files(1).name);
end

function [W1_rad_s, time_s, offsets_ppm] = buildCaseSequence(caseIdx, caseFolder, gamma_rad_per_uT_s, post_prep_delay_s)
    switch caseIdx
        case 1
            [W1_rad_s, time_s] = makeBlockPulse(2.0, 15.0, post_prep_delay_s, gamma_rad_per_uT_s);
            offsets_ppm = [-300, -15:0.1:15];
        case 2
            [W1_rad_s, time_s] = makeBlockPulse(2.0, 2.0, post_prep_delay_s, gamma_rad_per_uT_s);
            offsets_ppm = [-300, -15:0.1:15];
        case 3
            [W1_rad_s, time_s] = makeBlockPulse(2.0, 2.0, post_prep_delay_s, gamma_rad_per_uT_s);
            offsets_ppm = [-300, -15:0.1:15];
        case 4
            [W1_rad_s, time_s] = makeBlockPulse(3.7, 0.005, post_prep_delay_s, gamma_rad_per_uT_s);
            offsets_ppm = [-300, -2:0.05:2];
        case 5
            [pulse_w1_rad_s, pulse_dt_s] = readRfCsv(caseFolder);
            [W1_rad_s, time_s] = makePulseTrain(pulse_w1_rad_s, pulse_dt_s, 1, 0.005, post_prep_delay_s);
            offsets_ppm = [-300, -2:0.02:2];
        case 6
            [pulse_w1_rad_s, pulse_dt_s] = readRfCsv(caseFolder);
            [W1_rad_s, time_s] = makePulseTrain(pulse_w1_rad_s, pulse_dt_s, 36, 0.005, post_prep_delay_s);
            offsets_ppm = [-300, -15:0.1:15];
        case 7
            [pulse_w1_rad_s, pulse_dt_s] = readRfCsv(caseFolder);
            [W1_rad_s, time_s] = makePulseTrain(pulse_w1_rad_s, pulse_dt_s, 36, 0.005, post_prep_delay_s);
            offsets_ppm = [-300, -15:0.1:15];
        case 8
            [pulse_w1_rad_s, pulse_dt_s] = makeBlockPulseSamples(3.7, 0.005, gamma_rad_per_uT_s);
            [W1_rad_s, time_s] = makePulseTrain(pulse_w1_rad_s, pulse_dt_s, 2, 0.0001, post_prep_delay_s);
            offsets_ppm = [-300, -2:0.05:2];
        otherwise
            error('Unsupported case index: %d', caseIdx);
    end
end

function [W1_rad_s, time_s] = makeBlockPulse(B1_uT, duration_s, delay_s, gamma_rad_per_uT_s)
    W1_rad_s = [B1_uT * gamma_rad_per_uT_s, 0];
    time_s = [duration_s, duration_s + delay_s];
end

function [pulse_w1_rad_s, pulse_dt_s] = makeBlockPulseSamples(B1_uT, duration_s, gamma_rad_per_uT_s)
    pulse_w1_rad_s = B1_uT * gamma_rad_per_uT_s;
    pulse_dt_s = duration_s;
end

function [pulse_w1_rad_s, pulse_dt_s] = readRfCsv(caseFolder)
    csvPath = firstFile(caseFolder, 'rf_pulse.csv');
    pulseData = readmatrix(csvPath);
    pulse_w1_rad_s = pulseData(:, 2)' * 2 * pi;
    pulse_dt_s = 0.050 / numel(pulse_w1_rad_s);
end

function [W1_rad_s, time_s] = makePulseTrain(pulse_w1_rad_s, pulse_dt_s, nPulses, interpulseDelay_s, finalDelay_s)
    W1_rad_s = [];
    dt_s = [];

    for pulseIdx = 1:nPulses
        W1_rad_s = [W1_rad_s, pulse_w1_rad_s]; %#ok<AGROW>
        dt_s = [dt_s, repmat(pulse_dt_s, 1, numel(pulse_w1_rad_s))]; %#ok<AGROW>

        if pulseIdx < nPulses
            W1_rad_s = [W1_rad_s, 0]; %#ok<AGROW>
            dt_s = [dt_s, interpulseDelay_s]; %#ok<AGROW>
        end
    end

    W1_rad_s = [W1_rad_s, 0];
    dt_s = [dt_s, finalDelay_s];
    time_s = cumsum(dt_s);
end

function [T_s, poolFractions, exchangeRates_Hz, poolOffsets_rad_s] = buildPoolArrays(poolData, B0_T, gamma_rad_per_uT_s)
    T_s = [];
    poolFractions = [];
    exchangeToWater_Hz = [];
    poolOffsets_rad_s = [];

    poolNames = fieldnames(poolData);
    waterIdx = find(contains(lower(poolNames), 'water'), 1);
    if isempty(waterIdx)
        error('No water_pool entry was found in YAML data.');
    end

    waterName = poolNames{waterIdx};
    waterPool = poolData.(waterName);
    waterFraction = getFieldCI(waterPool, 'f');

    T_s = [T_s, getFieldCI(waterPool, 't1'), getFieldCI(waterPool, 't2')];
    poolFractions = [poolFractions, waterFraction];
    poolOffsets_rad_s = [poolOffsets_rad_s, 0];
    waterExchangeOut_Hz = 0;

    for i = 1:numel(poolNames)
        name = poolNames{i};
        if strcmpi(name, waterName)
            continue;
        end

        pool = poolData.(name);
        poolFraction = getFieldCI(pool, 'f');
        poolExchange_Hz = getFieldCI(pool, 'k');

        T_s = [T_s, getFieldCI(pool, 't1'), getFieldCI(pool, 't2')]; %#ok<AGROW>
        poolFractions = [poolFractions, poolFraction]; %#ok<AGROW>
        poolOffsets_rad_s = [poolOffsets_rad_s, getFieldCI(pool, 'dw') * B0_T * gamma_rad_per_uT_s]; %#ok<AGROW>
        exchangeToWater_Hz = [exchangeToWater_Hz, poolExchange_Hz]; %#ok<AGROW>
        waterExchangeOut_Hz = waterExchangeOut_Hz + (poolFraction / waterFraction) * poolExchange_Hz;
    end

    exchangeRates_Hz = [waterExchangeOut_Hz, exchangeToWater_Hz];
end

function value = getFieldCI(structValue, targetField)
    fields = fieldnames(structValue);
    idx = find(strcmpi(fields, targetField), 1);
    if isempty(idx)
        error('Required field "%s" was not found.', targetField);
    end

    rawValue = structValue.(fields{idx});
    if ischar(rawValue) || isstring(rawValue)
        value = str2double(rawValue);
    else
        value = double(rawValue);
    end
end

function poolData = readBmsimYaml(filepath)
    text = fileread(filepath);
    text = regexprep(text, '#[^\n\r]*', '');
    poolData = struct();

    pattern = '([''"]?[a-zA-Z0-9_-]+[''"]?)\s*:\s*\{([^{}]+)\}';
    matches = regexp(text, pattern, 'tokens');

    for i = 1:numel(matches)
        poolName = strrep(strrep(matches{i}{1}, '''', ''), '"', '');
        propsText = matches{i}{2};
        propsText = strrep(propsText, newline, ',');
        propsText = strrep(propsText, char(13), ',');
        propPairs = strsplit(propsText, ',');
        poolData.(poolName) = struct();

        for j = 1:numel(propPairs)
            pairText = strtrim(propPairs{j});
            if isempty(pairText)
                continue;
            end

            keyValue = strsplit(pairText, ':');
            if numel(keyValue) < 2
                continue;
            end

            key = strrep(strrep(strtrim(keyValue{1}), '''', ''), '"', '');
            valueText = strtrim(keyValue{2});
            numericValue = str2double(valueText);

            if ~isnan(numericValue)
                poolData.(poolName).(key) = numericValue;
            else
                poolData.(poolName).(key) = valueText;
            end
        end
    end
end

function [Mz] = BlochMcConnellOriginalSolver(T, W, Conc, C, w, W1, time, dimension)
    n = length(W1);
    loop = T(end) / time(end);
    Mz = zeros(1, length(w));
    t = [time(1), diff(time)];

    nPools = length(Conc);
    B = zeros(nPools * 3, 1);
    B((1:nPools) .* 3) = Conc ./ T(1:2:end-1);
    crusherGradient = zeros(nPools * 3, 1);
    crusherGradient((1:nPools) .* 3) = ones(nPools, 1);

    for l = 1:length(w)
        if strcmp(dimension, '2D') || l == 1
            M0 = zeros(nPools * 3, 1);
            M0((1:nPools) .* 3) = Conc;
        elseif strcmp(dimension, '3D')
            M0 = M0_3D;
        end

        A = zeros(nPools * 3, nPools * 3, n);
        invAB = zeros(length(B), n);
        expmAT = zeros(nPools * 3, nPools * 3, n);
        once = true;

        for j = 1:loop
            for i = 1:n
                if once
                    for k = 1:nPools
                        idx = (k - 1) * 3 + 1:(k - 1) * 3 + 3;
                        A(idx, idx, i) = ...
                            -[1 / T(2 * (k - 1) + 2) + C(k),  (W(k) - w(l)),                    0; ...
                              -(W(k) - w(l)),                    1 / T(2 * (k - 1) + 2) + C(k),  W1(i); ...
                               0,                               -W1(i),                         1 / T(2 * (k - 1) + 1) + C(k)];

                        if k ~= 1
                            A(sub2ind(size(A), [(k - 1) * 3 + 1, (k - 1) * 3 + 2, (k - 1) * 3 + 3], [1, 2, 3], ones(1, 3) .* i)) = ...
                                ones(1, 3) .* (Conc(k) / Conc(1) * C(k));
                            A(sub2ind(size(A), [1, 2, 3], [(k - 1) * 3 + 1, (k - 1) * 3 + 2, (k - 1) * 3 + 3], ones(1, 3) .* i)) = ...
                                ones(1, 3) .* C(k);
                        end
                    end

                    invAB(:, i) = A(:, :, i) \ B;
                    expmAT(:, :, i) = expm(A(:, :, i) * t(i));
                    Mzt = expmAT(:, :, i) * (M0 + invAB(:, i)) - invAB(:, i);
                    M0 = Mzt;
                else
                    Mzt = expmAT(:, :, i) * (M0 + invAB(:, i)) - invAB(:, i);
                    M0 = Mzt;
                end
            end
            once = false;
            M0 = M0 .* crusherGradient;
        end

        Mz(l) = Mzt(3);
        M0_3D = Mzt;
    end
end

function [offsets, data, names] = readParticipantCase(officialFile, caseIdx)
    cells = readcell(officialFile, 'Sheet', sprintf('case %d', caseIdx));
    [nRows, nCols] = size(cells);

    rawNames = cells(11, 2:nCols);
    names = strings(1, nCols - 1);
    for c = 1:numel(rawNames)
        if ischar(rawNames{c}) || isstring(rawNames{c})
            names(c) = string(rawNames{c});
        end
    end

    offsets = nan(nRows - 11, 1);
    data = nan(nRows - 11, nCols - 1);

    for r = 12:nRows
        offsetValue = cells{r, 1};
        if isnumeric(offsetValue)
            offsets(r - 11) = offsetValue;
        elseif ischar(offsetValue) || isstring(offsetValue)
            token = regexp(char(offsetValue), '[-+]?\d*\.?\d+', 'match', 'once');
            if ~isempty(token)
                offsets(r - 11) = str2double(token);
            end
        end

        for c = 2:nCols
            value = cells{r, c};
            if isnumeric(value) && isscalar(value)
                data(r - 11, c - 1) = value;
            elseif ischar(value) || isstring(value)
                data(r - 11, c - 1) = str2double(value);
            end
        end
    end

    validRows = ~isnan(offsets);
    offsets = offsets(validRows);
    data = data(validRows, :);

    validCols = sum(~isnan(data), 1) >= max(20, floor(0.8 * size(data, 1)));
    data = data(:, validCols);
    names = names(validCols);
end
