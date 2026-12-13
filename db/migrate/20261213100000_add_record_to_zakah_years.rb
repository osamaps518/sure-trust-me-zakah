# A completed year's row gains the start it was counted from, its outcome and
# the record of what counted, and keeps the date it was paid instead of the
# time of the click (docs/adr-zakah/ADR-0008).
#
# Rows saved before this hold only due and incomplete years: one with an
# amount becomes due, one without becomes unknown. Each paid_at becomes a date
# in its family's time zone, worked out in Ruby because the zone names are
# Rails's. Rolling back puts paid_at at the start of that date in the same
# zone, and drops every start, outcome and record.
class AddRecordToZakahYears < ActiveRecord::Migration[8.1]
  class ZakahYearRecord < ActiveRecord::Base
    self.table_name = "zakah_years"
  end

  def up
    add_column :zakah_years, :start_on, :date
    add_column :zakah_years, :outcome, :string
    add_column :zakah_years, :paid_on, :date
    add_column :zakah_years, :record, :jsonb, null: false, default: {}

    execute <<~SQL
      UPDATE zakah_years
      SET outcome = CASE WHEN due_amount IS NULL THEN 'unknown' ELSE 'due' END
    SQL
    paid_years.where.not(paid_at: nil).each do |year|
      year.update_columns(paid_on: year.paid_at.in_time_zone(time_zone(year.timezone)).to_date)
    end

    change_column_null :zakah_years, :outcome, false
    remove_column :zakah_years, :paid_at
    add_check_constraint :zakah_years, "outcome IN ('due', 'nothing_due', 'unknown')", name: "chk_zakah_years_outcome"
    add_check_constraint :zakah_years, "(due_amount IS NOT NULL) = (outcome = 'due')", name: "chk_zakah_years_due_amount"
    add_check_constraint :zakah_years, "paid_on IS NULL OR outcome = 'due'", name: "chk_zakah_years_paid_on"
  end

  def down
    remove_check_constraint :zakah_years, name: "chk_zakah_years_paid_on"
    remove_check_constraint :zakah_years, name: "chk_zakah_years_due_amount"
    remove_check_constraint :zakah_years, name: "chk_zakah_years_outcome"
    add_column :zakah_years, :paid_at, :datetime

    paid_years.where.not(paid_on: nil).each do |year|
      year.update_columns(paid_at: year.paid_on.in_time_zone(time_zone(year.timezone)))
    end

    remove_column :zakah_years, :record
    remove_column :zakah_years, :paid_on
    remove_column :zakah_years, :outcome
    remove_column :zakah_years, :start_on
  end

  private
    def paid_years
      ZakahYearRecord.reset_column_information
      ZakahYearRecord.joins("JOIN users ON users.id = zakah_years.user_id JOIN families ON families.id = users.family_id")
                     .select("zakah_years.*, families.timezone")
    end

    # Family#resolved_time_zone's rule, without its logging: a name Rails
    # doesn't know falls back to the app's zone.
    def time_zone(name)
      ActiveSupport::TimeZone[name.to_s] || Time.zone
    end
end
