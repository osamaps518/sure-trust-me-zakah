# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/migrate/20261213100000_add_record_to_zakah_years")

class AddRecordToZakahYearsMigrationTest < ActiveSupport::TestCase
  NEW_COLUMNS = %w[start_on outcome paid_on record].freeze

  setup do
    @user = users(:family_admin)
    @user.family.update!(timezone: "America/New_York")
    run_migration(:down)
    @paid = insert_year(Date.new(2026, 6, 16), due_amount: 500, currency: "USD", paid_at: Time.utc(2026, 6, 17, 2, 30))
    @unpaid = insert_year(Date.new(2027, 6, 6), due_amount: 250, currency: "USD")
    @no_amount = insert_year(Date.new(2028, 5, 25))
  end

  # The migration changes the table; drop what the model cached.
  teardown do
    ZakahYear.reset_column_information
  end

  test "up gives each saved year its outcome and the family's date paid" do
    run_migration(:up)

    paid, unpaid, no_amount = [ @paid, @unpaid, @no_amount ].map { |id| ZakahYear.find(id) }
    assert_equal [ "due", "due", "unknown" ], [ paid.outcome, unpaid.outcome, no_amount.outcome ]
    assert_equal [ Date.new(2026, 6, 16), nil, nil ], [ paid.paid_on, unpaid.paid_on, no_amount.paid_on ]
    assert_equal [ Money.new(500, "USD"), Money.new(250, "USD"), nil ], [ paid.due, unpaid.due, no_amount.due ]
    [ paid, unpaid, no_amount ].each do |year|
      assert_nil year.start_on
      assert_equal({}, year.record)
    end
  end

  test "down puts paid_at back at the start of the date paid and drops the new columns" do
    run_migration(:up)
    run_migration(:down)

    assert_equal ActiveSupport::TimeZone["America/New_York"].local(2026, 6, 16), paid_at_of(@paid)
    assert_nil paid_at_of(@unpaid)
    assert_empty NEW_COLUMNS & ActiveRecord::Base.connection.columns(:zakah_years).map(&:name)
  end

  private

    def run_migration(direction)
      ActiveRecord::Migration.suppress_messages do
        AddRecordToZakahYears.new.migrate(direction)
      end
      ZakahYear.reset_column_information
    end

    def insert_year(anniversary_on, due_amount: nil, currency: nil, paid_at: nil)
      connection.select_value(<<~SQL)
        INSERT INTO zakah_years (user_id, anniversary_on, due_amount, currency, paid_at, created_at, updated_at)
        VALUES (#{quote(@user.id)}, #{quote(anniversary_on)}, #{quote(due_amount)}, #{quote(currency)}, #{quote(paid_at)}, NOW(), NOW())
        RETURNING id
      SQL
    end

    def paid_at_of(id)
      connection.select_all("SELECT paid_at FROM zakah_years WHERE id = #{quote(id)}").cast_values.sole
    end

    def connection = ActiveRecord::Base.connection
    def quote(value) = connection.quote(value)
end
