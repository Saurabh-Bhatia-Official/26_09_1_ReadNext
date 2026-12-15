package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "subscription_history")
public class SubscriptionHistoryEntity {
    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;

    @Column(name = "from_plan", nullable = false, length = 16)
    private String fromPlan;

    @Column(name = "to_plan", nullable = false, length = 16)
    private String toPlan;

    @Column(nullable = false, length = 24)
    private String status;

    @Column(name = "payment_ref", length = 128)
    private String paymentRef;

    @Column(name = "amount_cents", nullable = false)
    private long amountCents = 0L;

    @Column(length = 255)
    private String note;

    @Column(name = "created_at", nullable = false)
    private long createdAt;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getFromPlan() { return fromPlan; }
    public void setFromPlan(String fromPlan) { this.fromPlan = fromPlan; }
    public String getToPlan() { return toPlan; }
    public void setToPlan(String toPlan) { this.toPlan = toPlan; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getPaymentRef() { return paymentRef; }
    public void setPaymentRef(String paymentRef) { this.paymentRef = paymentRef; }
    public long getAmountCents() { return amountCents; }
    public void setAmountCents(long amountCents) { this.amountCents = amountCents; }
    public String getNote() { return note; }
    public void setNote(String note) { this.note = note; }
    public long getCreatedAt() { return createdAt; }
    public void setCreatedAt(long createdAt) { this.createdAt = createdAt; }
}
