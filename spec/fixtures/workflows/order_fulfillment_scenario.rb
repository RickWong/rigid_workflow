# frozen_string_literal: true
class OrderFulfillmentScenario < RigidWorkflow::Workflow
  class ReserveInventoryActivity < RigidWorkflow::Activity
    def perform(order_id:, items:, **)
      { reservation_id: "res-#{SecureRandom.hex(4)}", items: items }
    end
  end

  class ReleaseInventoryActivity < RigidWorkflow::Activity
    def perform(reservation_id:, **)
      { released: true, reservation_id: reservation_id }
    end
  end

  class ChargePaymentActivity < RigidWorkflow::Activity
    def perform(order_id:, amount:, **)
      { transaction_id: "txn-#{SecureRandom.hex(4)}", charged: amount }
    end
  end

  class GenerateShippingLabelActivity < RigidWorkflow::Activity
    def perform(order_id:, address:, **)
      {
        label_url: "https://shipping.example.com/#{order_id}",
        address: address
      }
    end
  end

  class NotifyCustomerActivity < RigidWorkflow::Activity
    def perform(template:, order_id:, **)
      { notified: true, template: template }
    end
  end

  def run
    order_id = @params[:order_id] || "ORD-001"
    items = @params[:items] || [{ sku: "ITEM-1", quantity: 1 }]
    amount = @params[:amount] || 99.99
    address = @params[:address] || "123 Test St"

    inventory_result =
      step :reserve_inventory,
           ReserveInventoryActivity,
           input: {
             order_id: order_id,
             items: items
           }

    begin
      step :charge_payment,
           ChargePaymentActivity,
           input: {
             order_id: order_id,
             amount: amount
           }

      step :generate_shipping,
           GenerateShippingLabelActivity,
           input: {
             order_id: order_id,
             address: address
           }

      step :confirm_order,
           NotifyCustomerActivity,
           input: {
             template: "order_confirmed",
             order_id: order_id
           }
    rescue RigidWorkflow::ActivityFailedError => _
      step :release_inventory,
           ReleaseInventoryActivity,
           input: {
             reservation_id: inventory_result[:reservation_id]
           }

      step :notify_payment_failed,
           NotifyCustomerActivity,
           input: {
             template: "payment_failed",
             order_id: order_id
           }
      raise
    end
  end
end
