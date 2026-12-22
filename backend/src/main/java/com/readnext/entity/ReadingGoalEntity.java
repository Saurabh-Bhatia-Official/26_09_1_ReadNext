package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "reading_goals")
public class ReadingGoalEntity {
    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "user_id", nullable = false, unique = true, length = 36)
    private String userId;

    @Column(name = "daily_pages_target", nullable = false)
    private int dailyPagesTarget = 20;

    @Column(name = "daily_minutes_target", nullable = false)
    private int dailyMinutesTarget = 30;

    @Column(name = "weekly_docs_target", nullable = false)
    private int weeklyDocsTarget = 3;

    @Column(name = "reminder_enabled", nullable = false)
    private boolean reminderEnabled = false;

    @Column(name = "reminder_hour", nullable = false)
    private int reminderHour = 20;

    @Column(name = "reminder_minute", nullable = false)
    private int reminderMinute = 0;

    @Column(name = "updated_at", nullable = false)
    private long updatedAt;

    @Column(nullable = false)
    private long version = 1L;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public int getDailyPagesTarget() { return dailyPagesTarget; }
    public void setDailyPagesTarget(int dailyPagesTarget) { this.dailyPagesTarget = dailyPagesTarget; }
    public int getDailyMinutesTarget() { return dailyMinutesTarget; }
    public void setDailyMinutesTarget(int dailyMinutesTarget) { this.dailyMinutesTarget = dailyMinutesTarget; }
    public int getWeeklyDocsTarget() { return weeklyDocsTarget; }
    public void setWeeklyDocsTarget(int weeklyDocsTarget) { this.weeklyDocsTarget = weeklyDocsTarget; }
    public boolean isReminderEnabled() { return reminderEnabled; }
    public void setReminderEnabled(boolean reminderEnabled) { this.reminderEnabled = reminderEnabled; }
    public int getReminderHour() { return reminderHour; }
    public void setReminderHour(int reminderHour) { this.reminderHour = reminderHour; }
    public int getReminderMinute() { return reminderMinute; }
    public void setReminderMinute(int reminderMinute) { this.reminderMinute = reminderMinute; }
    public long getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(long updatedAt) { this.updatedAt = updatedAt; }
    public long getVersion() { return version; }
    public void setVersion(long version) { this.version = version; }
}
