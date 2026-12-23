%% ev_study.m - 24-hour EV charging impact on the ev_feeder Simulink model
% Put this file in the same folder as ev_feeder.slx and run it.
% It replaces init_params.m (it sets P and Q itself for every hour).
clear; clc; close all;
mdl = 'ev_feeder';
load_system(mdl);

%% ---------- 1. Assumptions (edit here) ----------
nBus         = 6;
housesPerBus = 14;                  % 84 houses in total
PpeakHouse   = 2.5e3;               % W per house at the evening peak
pfBase       = 0.9;                 % base load power factor
Pch     = 7.4e3;
Eday    = 12e3;
penList = [0 0.3 0.6 1.0];     % EV penetration (fraction of houses)
Vbase        = 415*sqrt(2)/sqrt(3); % peak phase volts = 1.0 pu (Phasor mode)
Vlim         = 0.94;                % lower voltage limit (pu)
Stx          = 500e3;               % transformer rating (VA)

% 24-h residential profile, entry h = hour (h-1):00 to h:00, peak = 1.0
prof = [0.45 0.40 0.38 0.37 0.38 0.45 0.60 0.75 0.70 0.60 0.55 0.55 ...
        0.55 0.52 0.50 0.52 0.60 0.75 0.90 1.00 0.98 0.90 0.75 0.58];

Pb = housesPerBus * PpeakHouse * prof(:);   % 24x1, W per bus
Qb = Pb * tan(acos(pfBase));                % 24x1, var per bus

%% ---------- 2. Run all scenarios ----------
strategies = {'Uncoordinated','OffPeak','ValleyFill'};
R = struct();  k = 0;
nScen = 1 + (numel(penList)-1)*numel(strategies);

for ip = 1:numel(penList)
    nEV = round(penList(ip)*housesPerBus);      % EVs per bus
    for is = 1:numel(strategies)
        if penList(ip) == 0 && is > 1, continue; end
        k = k + 1;
        if penList(ip) == 0, name = 'NoEV'; else, name = strategies{is}; end

        Pev = ev_load(name, nEV, nBus, Pb, Pch, Eday);   % 24 x nBus, W
        P24 = repmat(Pb,1,nBus) + Pev;
        Q24 = repmat(Qb,1,nBus);
        res = run_day(mdl, P24, Q24, Vbase, Stx);

        R(k).name    = name;
        R(k).pen     = nEV/housesPerBus;            % actual penetration
        R(k).nEVtot  = nEV*nBus;
        R(k).P24     = P24;
        R(k).Pev     = Pev;
        R(k).Vmin24  = res.Vmin24;
        R(k).Tx24    = res.Tx24;
        R(k).Loss24  = res.Loss24;
        R(k).Vmin    = min(res.Vmin24);
        R(k).TxPeak  = max(res.Tx24);
        R(k).LossKWh = sum(res.Loss24)/1000;
        R(k).EVkWh   = sum(Pev(:))/1000;
        fprintf('Scenario %2d/%d done: %-13s EVs/bus=%d  Vmin=%.4f  TxPeak=%.1f%%\n', ...
                k, nScen, name, nEV, R(k).Vmin, R(k).TxPeak);
    end
end
save('ev_results.mat','R');

%% ---------- 3. Summary table ----------
fprintf('\n%-14s %6s %6s %9s %10s %10s %10s  %s\n', ...
    'Strategy','Pen%','nEV','Vmin(pu)','TxPeak(%)','Loss(kWh)','EV(kWh)','Limits');
for i = 1:numel(R)
    bad = R(i).Vmin < Vlim || R(i).TxPeak > 100;
    flag = 'OK'; if bad, flag = 'VIOLATED'; end
    fprintf('%-14s %6.0f %6d %9.4f %10.1f %10.1f %10.1f  %s\n', R(i).name, ...
        100*R(i).pen, R(i).nEVtot, R(i).Vmin, R(i).TxPeak, R(i).LossKWh, R(i).EVkWh, flag);
end

%% ---------- 4. Plots (40% penetration vs no EV) ----------
iBase = find(strcmp({R.name},'NoEV'));
pick  = find(abs([R.pen] - round(0.4*housesPerBus)/housesPerBus) < 1e-9 & ~strcmp({R.name},'NoEV'));
hr = 1:24;
figure('Name','EV impact at ~40% penetration','Position',[100 80 760 840]);

subplot(3,1,1); hold on; grid on;
plot(hr, sum(R(iBase).P24,2)/1e3, 'k--', 'LineWidth', 1.5);
for i = pick, plot(hr, sum(R(i).P24,2)/1e3, 'LineWidth', 1.5); end
ylabel('Feeder active load (kW)'); legend([{'No EV'}, {R(pick).name}], 'Location','north');
title('Total feeder load');

subplot(3,1,2); hold on; grid on;
plot(hr, R(iBase).Vmin24, 'k--', 'LineWidth', 1.5);
for i = pick, plot(hr, R(i).Vmin24, 'LineWidth', 1.5); end
yline(Vlim,'r:','Limit 0.94 pu');
ylabel('Lowest bus voltage (pu)'); title('Minimum voltage (Bus 6)');

subplot(3,1,3); hold on; grid on;
plot(hr, R(iBase).Tx24, 'k--', 'LineWidth', 1.5);
for i = pick, plot(hr, R(i).Tx24, 'LineWidth', 1.5); end
yline(100,'r:','Rating');
ylabel('Transformer loading (%)'); xlabel('Hour of day (1 = 00:00-01:00)');

%% ======================= local functions =======================
function res = run_day(mdl, P24, Q24, Vbase, Stx)
% Runs the model once per hour with that hour's bus loads
    nBus = size(P24,2);
    res.Vmin24 = zeros(24,1);  res.Tx24 = zeros(24,1);  res.Loss24 = zeros(24,1);
    for h = 1:24
        assignin('base','P',P24(h,:));      % read by the load blocks
        assignin('base','Q',Q24(h,:));
        out = sim(mdl);

        V = zeros(1,nBus);
        for b = 1:nBus
            v = out.(sprintf('Vb%d',b));
            V(b) = mean(abs(v(end,:))) / Vbase;           % pu
        end
        Vh = out.Vabc(end,:);   Ih = out.Iabc(end,:);     % HV side, peak phasors
        S     = 1.5 * mean(abs(Vh)) * mean(abs(Ih));      % three-phase VA
        Psrc  = 0.5 * sum(real(Vh .* conj(Ih)));          % three-phase W
        Pload = sum(P24(h,:) .* V.^2);                    % constant-impedance loads

        res.Vmin24(h) = min(V);
        res.Tx24(h)   = 100 * S / Stx;
        res.Loss24(h) = abs(Psrc) - Pload;                % W
    end
end

function Pev = ev_load(name, nEV, nBus, Pb, Pch, Eday)
% 24 x nBus matrix of EV charging power (W), hourly averages
    Pev = zeros(24,nBus);
    if nEV == 0, return; end
    rng(100 + nEV);                                   % repeatable
    nMin = round(Eday/Pch*60);                        % charging minutes per EV
    switch name
        case {'Uncoordinated','OffPeak'}
            for b = 1:nBus
                m = zeros(1440,1);
                for e = 1:nEV
                    if strcmp(name,'Uncoordinated')
                        t0 = min(max(18.5 + 1.5*randn, 16), 23);   % arrive ~18:30
                    else
                        t0 = 23 + 4*rand;                          % start 23:00-03:00
                    end
                    idx = mod(round(t0*60) + (0:nMin-1), 1440) + 1;
                    m(idx) = m(idx) + Pch;
                end
                Pev(:,b) = mean(reshape(m,60,24),1)';
            end
        case 'ValleyFill'
            baseTot = nBus * Pb;                      % W, whole feeder
            Etot    = nBus*nEV*Pch*nMin/60;           % Wh to deliver
            cap     = nBus*nEV*Pch;                   % W max in any hour
            allowed = false(24,1);  allowed([19:24 1:7]) = true;   % plugged 18:00-07:00
            lo = min(baseTot);  hi = max(baseTot) + cap;
            for it = 1:60                              % bisection on the fill level
                L = (lo+hi)/2;
                p = min(max(L - baseTot, 0), cap) .* allowed;
                if sum(p) > Etot, hi = L; else, lo = L; end
            end
            p = p * Etot / sum(p);
            Pev = repmat(p/nBus, 1, nBus);
    end
end