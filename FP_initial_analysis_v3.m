function out = FP_initial_analysis_v3(resample_Hz, bin_factor, behavior_exist, DIO_exist)
% Created by Naoki Yamawaki 2023-09-15

%VERSION 1.4 (UPDATED 2023-09-29)
% 1) Added input arguments for behavior and DIO data (i.e., behavior data is not prerequisit and if data has DIO trace it can also be include) 

% What is does:
% 1) Import .mat file from doric studio and behaviorDEPOT
% 2) Resample signal to specified Hz
% 3) Find peaks above the alpha (in z-score)
% 4) Plot zscore histogram and identify new threshold based on 1st through in Kernel density estimate
% 5) Re-apply the new threshold (based on kd) to detect large peaks 
% 6) Caliculate the fraction of large events in immobile state vs non-immobile state 

%% Load .mat file created by FP_data_curation

[file, path] = uigetfile({'*.mat'},'Select .mat file with necessary data'); %choose .mat file that is output of "FP_data_curation.m"
load(file);


%extract time and signal vectors from "data"
time_raw   = time;
signal_raw = data;

resample_Hz = resample_Hz;            % should be the same as video fps
z_score_alpha_value = 1.95;          % for z-score threshold 1.95 = p = 0.05 (2-tailed):  
kd_window_size = 0.2;                 % for Kernel density estimate
bin_number = 100;   % for histogram

if resample_Hz == 0
    dt = nanmean(diff(time_raw));
    Fs = 1/dt(1);

    resample_Hz = Fs;
    bin_size = resample_Hz*bin_factor;    % bin for spike/sec and mean amp, recommned "1"
else

bin_size = resample_Hz*bin_factor;        % bin for spike/sec and mean amp, recommned "1"

end

%% Resample the fiber photometry signal to match the behavior data 
% First calculate the sampling rate of signal
% Then resamplethe signal 
% Then trim signal length 

dt = nanmean(diff(time_raw));
Fs = 1/dt(1);

[P,Q] = rat(resample_Hz/Fs);
signal_rs = resample(signal_raw, P, Q);

binNum = fix(length(signal_rs)/resample_Hz);
trim = binNum*resample_Hz;

for k = 1:size(signal_rs,2)
    signal_rs_trim(k,:) = signal_rs(1:trim,k);
end

%create new time for resampled signal_rs_trim 
time_rs_points = 0:length(signal_rs_trim) - 1;
time_rs_points = time_rs_points';
time_rs_sec = (time_rs_points / max(time_rs_points)) * binNum;
time_rs_min = time_rs_sec / 60;

%% Find peaks above 1 alpha (=1.645) and convert peak location points to mins 

for k = 1 : size(signal_rs_trim,1)
    [peakAmp_1{k},peakLocation_1{k}] = findpeaks(signal_rs_trim(k,:),'MinPeakHeight',z_score_alpha_value);
    peakLocation_1_time_min{k} = time_rs_min(peakLocation_1{:,k});
end

if size(peakAmp_1,2) > 1
    peakAmp_1               = padcat(peakAmp_1{:});
    %peakLocation_1          = padcat(peakLocation_1{:});
    peakLocation_1_time_min = padcat(peakLocation_1_time_min{:});
else 
    peakAmp_1 = cell2mat(peakAmp_1);
    peakLocation_1_time_min = cell2mat(peakLocation_1_time_min);
end


%% Kernel density distribution for amplitude (all sweeps)

[kd_f,kd_x] = ksdensity(peakAmp_1(:),'Bandwidth',kd_window_size);

for k = 1 : size(signal_rs_trim,1)
    [kd_f2(:,k),kd_x2(:,k)] = ksdensity(peakAmp_1(k,:),'Bandwidth',kd_window_size);
end

%find trough(s) in KD
[kd_trough, kd_trough_points] = findpeaks(-kd_f);
kd_trough = -kd_trough;
kd_trough_x = kd_x(kd_trough_points);
Thre = kd_trough_x(1); %use first trough as a threshold for separating small to large responses

%findpeaks based on new threshold in zscore
for k = 1 : size(signal_rs_trim,1)
    [peakAmp_2{k}, peakLocation_2{k}] = findpeaks(signal_rs_trim(k,:),'MinPeakHeight',Thre);
    peakLocation_2_time_min{k} = time_rs_min(peakLocation_2{:,k});
end

if size(peakAmp_2,2) > 1
    peakAmp_2               = padcat(peakAmp_2{:});
    peakLocation_2          = padcat(peakLocation_2{:});
    peakLocation_2_time_min = padcat(peakLocation_2_time_min{:});
else
    peakAmp_2               = cell2mat(peakAmp_2);
    peakLocation_2          = cell2mat(peakLocation_2);
    peakLocation_2_time_min = cell2mat(peakLocation_2_time_min);
end


%% Calculate event per sec and meanAmp per sec

%create # of points that is the same length as signal_rs_trim
points = 1:trim;
points = repmat(points,size(signal_rs_trim,1),1);
points = points';

%create logical value indicating the points where events were detected
%using first threshold
for k = 1 : size(signal_rs_trim,1)
    ind_point(:,k) = ismember(points(:,k),peakLocation_1{:,k});
    ind_amp(:,k) = double(ind_point(:,k)); %convert logical value into double
end

%place peakAmp_1 values in row position defined by peakLocation_in_points_1 in ind_amp vector

for i = 1 : size(signal_rs_trim,1) 
    for k = 1 : length(peakAmp_1) - sum(isnan(peakAmp_1(i,:)))
        ind_amp(peakLocation_1{i}(k),i) = peakAmp_1(i,k); 
    end
end

%using second threshold
for k = 1 : size(signal_rs_trim,1)
    ind_point_2(:,k) = ismember(points(:,k),peakLocation_2(k,:));
    ind_amp_2(:,k) = double(ind_point_2(:,k)); %convert logical value into double
end


for i = 1 : size(signal_rs_trim,1)
    counter = 1;
    for k = 1 : length(peakAmp_2(i,:))
        if ~isnan(peakAmp_2(i,k)) %check if an element is not NaN, it it is not NaN, then it will move to the next code below
            ind_amp_2(peakLocation_2(i,k),i) = peakAmp_2(i,k);
            counter = counter + 1;
        end
    end
end

%for i = 1 : size(signal_rs_trim,1)

%    for k = 1 : length(peakAmp_2) - sum(isnan(peakAmp_2(i,:)))
%        ind_amp_2(peakLocation_2(i,k),i) = peakAmp_2(i,k);
%    end
%end

%calculate spike/sec and spikeMeanAmp/sec
%using first threshold values
for k = 1:binNum
    eventPerSec(k,:) = sum(ind_point(resample_Hz*k - (resample_Hz - 1) : resample_Hz *k,:));
    eventMeanAmpPerSec(k,:) = mean(ind_amp(resample_Hz*k - (resample_Hz - 1) : resample_Hz *k,:));
end

if bin_size > resample_Hz
    for i = 1:fix(length(eventPerSec)/bin_factor)
        eventPerSec_binned(i,:) = sum(eventPerSec(i*bin_factor - (bin_factor-1):bin_factor*i,:));
        eventMeanAmpPerSec_binned(i,:) = sum(eventMeanAmpPerSec(i*bin_factor - (bin_factor-1):bin_factor*i,:));
    end
else
    eventPerSec_binned = eventPerSec;
    eventMeanAmpPerSec_binned = eventMeanAmpPerSec;
end


%using second threshold values
for k = 1:binNum
    eventPerSec_2(k,:) = sum(ind_point_2(resample_Hz*k - (resample_Hz - 1) : resample_Hz *k,:));
    eventMeanAmpPerSec_2(k,:) = mean(ind_amp_2(resample_Hz*k - (resample_Hz - 1) : resample_Hz *k,:));
end

if bin_size > resample_Hz
    for i = 1:fix(length(eventPerSec_2)/bin_factor)
        eventPerSec_binned_2(i,:) = sum(eventPerSec_2(i*bin_factor - (bin_factor-1):bin_factor*i,:));
        eventMeanAmpPerSec_binned_2(i,:) = sum(eventMeanAmpPerSec_2(i*bin_factor - (bin_factor-1):bin_factor*i,:));
    end
else
    eventPerSec_binned_2 = eventPerSec_2;
    eventMeanAmpPerSec_binned_2 = eventMeanAmpPerSec_2;
end

%------------------------------------------------------------------
if behavior_exist == 1

    if length(signal_rs_trim) < length(freeze_vector) %if photometry data is shorter than behavior data
        
        for k = 1 : size(freeze_vector,2)
            freeze_vector_trim(:,k) = freeze_vector(1:length(signal_rs_trim),k); %make the vector length the same as the signal_rs
        end

    else %if the photometry data is longer than the behavior data
        
        for k = 1 : size(signal_rs_trim,1)
            signal_rs_temp(:,k) = signal_rs_trim(k,1:length(freeze_vector)); 
        end
            
        signal_rs_trim = signal_rs_temp;
        time_rs_min = time_rs_min(1:length(freeze_vector));
        freeze_vector_trim = freeze_vector;

    end

    %extract immobile time in min 
    for k = 1 : size(freeze_vector_trim,2)
        immobile_time_min{k} = time_rs_min(freeze_vector_trim(:,k) == 1);
    end

    %extract non-immobile time in min
    for k = 1 : size(freeze_vector_trim,2)
        no_immobile_time_min{k} = time_rs_min(freeze_vector_trim(:,k) == 0);
    end

    %Within the immobile_time_min, find a time point that matches with the extracted peak response 
    for k = 1 : size(immobile_time_min,2)
        index{k} = ismember(immobile_time_min{k},peakLocation_2_time_min(:,k));
        immobile_state_totalPeakcounts(:,k) = sum(index{k}(:));
    end

    %Fraction of large calcium events in specific state
    for k = 1 : size(immobile_state_totalPeakcounts,2)
        eventfrac_immobile_state(:,k) = immobile_state_totalPeakcounts(:,k)/length(peakLocation_2_time_min(:,k));
    end

    %Large calcium events per fraction of freezing in recording session
    %Number of large Ca event in immobile state / immobile state time in entire sesssion
    %Number of large Ca event in mobile state / mobile state time in entire sesssion

    for k = 1 : size(immobile_state_totalPeakcounts,2)
        eventsPerImmobileStateTime(:,k) = immobile_state_totalPeakcounts(:,k) / (sum(freeze_vector_trim(:,k),'omitnan') / resample_Hz);
        eventsPerMobileStateTime(:,k)   = ((length(peakLocation_2_time_min(:,k)) - sum(isnan(peakLocation_2_time_min(:,k)))) - immobile_state_totalPeakcounts(:,k)) / (((length(freeze_vector_trim(:,k)) - sum(isnan(freeze_vector_trim(:,k)))) - sum(freeze_vector_trim(:,k),'omitnan')) / resample_Hz);
    end

end


%% Plot z-score and identified peaks
figure;
for k = 1 : min(size(signal_rs_trim))
    ax(1) = subplot(2,min(size(signal_rs_trim)),k);
    plot(time_rs_min,signal_rs_trim(:,k));
    hold on
    plot(peakLocation_1_time_min(:,k),peakAmp_1(k,:),'ok'); %plot peaks above 1 alph
    hold on

if DIO_exist == 1
    plot(time(:,k)/60,DIO_2(1:length(time),k) + z_score_alpha_value - 5,'k');
end

    hline(z_score_alpha_value,'r-');
    set(gca,'tickdir','out');
    set(ax,'YLim',[-5 max(signal_rs_trim(:)+5)])
    box off
    ylabel('z-score');
    xlabel('Time (min)');
end

    
%% Plot peaks for larger signals and overlay with behavior data
for k = 1 : size(signal_rs_trim,2)
    ax(2) = subplot(2,size(signal_rs_trim,2),k + size(signal_rs_trim,2));

    if behavior_exist == 1 
        plot(time_rs_min,signal_rs_trim(:,k)) %plot signal
        hold on
        plot(peakLocation_2_time_min(:,k),peakAmp_2(k,:),'ok'); %plot peaks above new threshold
        hold on
        plot(time_rs_min,freeze_vector_trim(:,k),'k-','linewidth',1);
        ylabel('zscore');
        xlabel('Time (min)');
        axis tight
        set(gca,'tickdir','out');
        set(ax,'YLim',[-5 max(signal_rs_trim(:)+5)])
        box off
    else 
        plot(time_rs_min,signal_rs_trim(:,k));
        hold on
        plot(peakLocation_2_time_min(:,k),peakAmp_2(k,:),'ok') %plot peaks above 1 alph
        hold on

        if DIO_exist == 1
            plot(time/60,DIO_2(:,k) + z_score_alpha_value - 5,'k');
        end

        ylabel('zscore');
        xlabel('Time (min)');
        axis tight
        set(gca,'tickdir','out');
        set(ax,'YLim',[-5 max(signal_rs_trim(:)+5)])
        box off
    end
end

%% Plot number of large Ca events per sec of immobile/mobile state
if behavior_exist == 1 

    figure
    plot([eventsPerImmobileStateTime;eventsPerMobileStateTime]);
    xlim([0 3]);
    ylim([0 1]);
    set(gca,'tickdir','out');
    box off
    set(gca,'XTick',[1 2],'XTickLabel',{'Immob.' 'Mob.'});
    ylabel('Number of Ca events per sec');
end

%% Histogram and kernel density distribution
    figure;

    subplot(1,2,1);
    yyaxis left
    histogram(peakAmp_1,bin_number,'EdgeColor','none','FaceAlpha',0.3); %plot histogram
    set(gca,'tickdir','out');
    ylabel('Counts');

    yyaxis right
    plot(nan,nan,kd_x,kd_f,'-','linewidth',2); %plot KD
    hold on;
    plot(kd_trough_x,kd_trough,'ok'); %plot trough points
    ylim([0 1]);
    vline(Thre,'k:') %plot vline to first trough
    xlabel('z-score');
    ylabel('Kernel density estimate');
    set(gca,'tickdir','out');
    box off

    subplot(1,2,2);
    for k = 1 : size(kd_x2,2);
        plot(kd_x2(:,k),kd_f2(:,k),'-','linewidth',1);  
        hold on;
    end
    xlabel('z-score');
    ylabel('Kernel density estimate');
    set(gca,'tickdir','out');
    box off
    legend


figure;
for k = 1 : size(kd_x2,2);
    ax_1(k) = subplot(1,size(kd_x2,2),k);
    plot(kd_x2(:,k),kd_f2(:,k),'-','linewidth',1); 
    set(gca,'tickdir','out');
    box off
    set(ax_1(k),'YLim',[-0.1 1]);   
    ylabel('Kernel density estimate');
    xlabel('z-score');
end

linkaxes(ax_1,'xy');

%% Make a plots using all events (amp and Hz) 
figure;

for k = 1:size(eventPerSec_binned,2)
    ax(1) = subplot(2,size(eventPerSec_binned,2),k);
    bar(eventPerSec_binned(:,k),'barwidth',1);
    hold on

    xlabel('Time (sec)')
    ylabel('spike/sec')
    set(gca,'TickDir','out')
    set(ax(1),'YLim',[-1 max(eventPerSec_binned(:))*1.5])
    box off
end

for k = 1:size(eventPerSec_binned,2)
    ax(2) = subplot(2,size(eventPerSec_binned,2), k + size(eventPerSec_binned,2));
    bar(eventMeanAmpPerSec_binned(:,k),'barwidth',1);

    xlabel('Time (sec)')
    ylabel('Mean amp')
    set(gca,'TickDir','out')
    set(ax(2),'YLim',[-0.2 max(eventMeanAmpPerSec_binned(:))*1.5])
    box off
end

    linkaxes(ax,'x');
    

%% Make a plots using larger events (amp and Hz)
figure;

for k = 1:size(eventPerSec_binned_2,2)
    ax(1) = subplot(2,size(eventPerSec_binned_2,2),k);
    bar(eventPerSec_binned_2(:,k),'barwidth',1);
    hold on

    xlabel('Time (sec)')
    ylabel('spike/sec (2nd thre)')
    set(gca,'TickDir','out')
    set(ax(1),'YLim',[-1 max(eventPerSec_binned_2(:))*1.5])
    box off
end

for k = 1:size(eventPerSec_binned_2,2)
    ax(2) = subplot(2,size(eventMeanAmpPerSec_binned_2,2),size(eventPerSec_binned_2,2) + k);
    bar(eventMeanAmpPerSec_binned_2(:,k),'barwidth',1);

    xlabel('Time (sec)')
    ylabel('Mean amp')
    set(gca,'TickDir','out')
    set(ax(2),'YLim',[-0.2 max(eventMeanAmpPerSec_binned_2(:))*1.5])
    box off
end
    linkaxes(ax,'x');

%% Outputs in workspace

output2=struct('Fs',Fs);        %original sampling rate
[output2(:).Fs_rs]              =deal(resample_Hz);
[output2(:).bin_factor]         =deal(bin_factor);

if DIO_exist == 1
    [output2(:).DIO_1]                =deal(DIO_1);
    [output2(:).DIO_2]                =deal(DIO_2);
    [output2(:).DIO_3]                =deal(DIO_3);
end

[output2(:).signal_raw]         =deal(signal_raw);
[output2(:).signal_rs]          =deal(signal_rs);
[output2(:).signal_rs_trim] =deal(signal_rs_trim);
[output2(:).time_raw]           =deal(time_raw);
[output2(:).time_rs_sec]        =deal(time_rs_sec);
[output2(:).time_rs_min]        =deal(time_rs_min);
[output2(:).threshold]          =deal(Thre);
[output2(:).ksd_trough_points]  =deal(kd_trough_x);
[output2(:).kd_trough_amp]      =deal(kd_trough);
[output2(:).peak_thre_1]        =deal(peakLocation_1);
[output2(:).peak_thre_2]        =deal(peakLocation_2);
[output2(:).eventPerSec]        =deal(eventPerSec);
[output2(:).eventMeanAmpPerSec] =deal(eventMeanAmpPerSec);
[output2(:).eventPerSec_2]        =deal(eventPerSec_2);
[output2(:).eventMeanAmpPerSec_2] =deal(eventMeanAmpPerSec_2);
[output2(:).ind_point]            =deal(ind_point);
[output2(:).ind_amp]              =deal(ind_amp);
[output2(:).ind_amp_2]            =deal(ind_amp_2);

if behavior_exist == 1 
    [output2(:).freeze_vector_trim]         =deal(freeze_vector_trim);
    [output2(:).eventfrac_immobile_state]   =deal(eventfrac_immobile_state);
    [output2(:).eventsPerImmobileStateTime] =deal(eventsPerImmobileStateTime);
    [output2(:).eventsPerMobileStateTime]   =deal(eventsPerMobileStateTime);
end

assignin('base','output2',output2);

end
