variable "billing_account" {
  type = string
}

variable "display_name" {
  type = string
}

variable "alert_email" {
  type = string
}

variable "project_id" {
  type = string
}

resource "google_monitoring_notification_channel" "email" {
  display_name = "${var.display_name}-email"
  type         = "email"
  labels = {
    email_address = var.alert_email
  }
}

resource "google_billing_budget" "zero_cost" {
  billing_account = var.billing_account
  display_name    = var.display_name

  budget_filter {
    projects = ["projects/${var.project_id}"]
  }

  amount {
    specified_amount {
      currency_code = "USD"
      units         = "0"
      nanos         = 0
    }
  }

  # $0.0 budget: GCP notifies on any spend in this project.
  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "CURRENT_SPEND"
  }

  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "FORECASTED_SPEND"
  }

  all_updates_rule {
    monitoring_notification_channels = [
      google_monitoring_notification_channel.email.id,
    ]
    disable_default_iam_recipients = true
  }
}

output "display_name" {
  value = google_billing_budget.zero_cost.display_name
}
