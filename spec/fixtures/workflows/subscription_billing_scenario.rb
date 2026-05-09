# frozen_string_literal: true
class SubscriptionBillingScenario < RigidWorkflow::Workflow
  class ChargePaymentActivity < RigidWorkflow::Activity
    def perform(customer_id:, amount:, payment_method_id: nil, attempt: 1, **)
      if @params[:force_failure] && attempt < 3
        raise "Simulated payment failure"
      end

      {
        success: true,
        transaction_id: "txn-#{SecureRandom.hex(4)}",
        amount: amount
      }
    end
  end

  class RecordPaymentActivity < RigidWorkflow::Activity
    def perform(transaction_id:, subscription_id:, **)
      { recorded: true, transaction_id: transaction_id }
    end
  end

  class SendReceiptActivity < RigidWorkflow::Activity
    def perform(customer_id:, amount:, **)
      { sent: true }
    end
  end

  class NotifyCustomerActivity < RigidWorkflow::Activity
    def perform(customer_id:, template:, reason: nil, **)
      { notified: true, template: template, reason: reason }
    end
  end

  class DowngradeAccountActivity < RigidWorkflow::Activity
    def perform(subscription_id:, **)
      { downgraded: true }
    end
  end

  def run
    customer_id = @params[:customer_id] || "cust-default"
    subscription_id = @params[:subscription_id] || "sub-default"
    amount = @params[:amount] || 29.99
    payment_method_id = @params[:payment_method_id] || "pm-default"

    begin
      payment_result =
        step :charge_payment,
             ChargePaymentActivity,
             input: {
               customer_id: customer_id,
               amount: amount,
               payment_method_id: payment_method_id
             },
             max_attempts: 3,
             retry_delay: 1.second

      step :record_payment,
           RecordPaymentActivity,
           input: {
             transaction_id: payment_result[:transaction_id],
             subscription_id: subscription_id
           }

      step :send_receipt,
           SendReceiptActivity,
           input: {
             customer_id: customer_id,
             amount: amount
           }

      step :complete, RecordPaymentActivity, input: { status: "completed" }
    rescue RigidWorkflow::ActivityFailedError => e
      step :notify_customer,
           NotifyCustomerActivity,
           input: {
             customer_id: customer_id,
             template: "payment_failed",
             reason: "Card declined"
           }

      step :downgrade_account,
           DowngradeAccountActivity,
           input: {
             subscription_id: subscription_id
           }

      step :notify_downgraded,
           NotifyCustomerActivity,
           input: {
             customer_id: customer_id,
             template: "account_downgraded"
           }

      step :complete, NotifyCustomerActivity, input: { status: "failed" }
    end
  end
end
