require "test_helper"

# Every file of Sure's own that mentions zakah, with the number of its lines that do. A file whose
# path says zakah is zakah's own and isn't read. The list and what it can't tell are in
# docs/design-zakah/zakah-in-sure.md; why it is pinned is in ADR-0012.
class ZakahSeamsTest < ActiveSupport::TestCase
  # Path => lines that mention zakah, in any case. Change it only with the design doc's list.
  SEAMS = {
    "app/controllers/settings/preferences_controller.rb" => 3,
    "app/helpers/application_helper.rb" => 6,
    "app/models/assistant.rb" => 1,
    "app/models/user.rb" => 5,
    "app/views/layouts/application.html.erb" => 1,
    "app/views/settings/preferences/show.html.erb" => 1,
    "config/locales/breadcrumbs/en.yml" => 1,
    "config/locales/views/layout/en.yml" => 1,
    "config/routes.rb" => 3,
    "db/migrate/20261205140000_make_maliki_the_default_madhab.rb" => 3,
    "db/schema.rb" => 13,
    "docs/onboarding/guide.md" => 1,
    "lib/tasks/demo_data.rake" => 4,
    "test/controllers/settings/preferences_controller_test.rb" => 22,
    "test/migrations/make_maliki_the_default_madhab_migration_test.rb" => 4,
    "test/models/assistant_test.rb" => 4,
    "test/models/user_test.rb" => 16
  }.freeze

  # The folders read. The repo's root holds untracked folders (worktrees, log, tmp, node_modules).
  FOLDERS = %w[app bin config db lib spec test docs].freeze

  # Folders under those that git doesn't track but a checkout can hold.
  UNTRACKED = %w[docs/reviews/ app/assets/builds/].freeze

  test "only the listed files mention zakah, each in the pinned number of lines" do
    found = mentions
    faults = (SEAMS.keys | found.keys).sort.filter_map do |path|
      pinned = SEAMS[path]
      count = found.fetch(path, 0)
      next if pinned == count

      "  #{path}: #{pinned ? "#{pinned} pinned" : "not listed"}, #{count} found"
    end

    assert faults.empty?, <<~MSG
      Zakah's seams in Sure's files differ from the list:
      #{faults.join("\n")}
      If the seam is meant, change SEAMS in this test and the list in docs/design-zakah/zakah-in-sure.md.
    MSG
  end

  private
    def mentions
      root = Rails.root.to_s + "/"
      FOLDERS.flat_map { Dir.glob("#{root}#{_1}/**/*", File::FNM_DOTMATCH) }.each_with_object({}) do |file, found|
        path = file.delete_prefix(root)
        next if path.downcase.include?("zakah") || path.start_with?(*UNTRACKED) || !File.file?(file)

        count = File.binread(file).each_line.count { _1.match?(/zakah/i) }
        found[path] = count if count.positive?
      end
    end
end
