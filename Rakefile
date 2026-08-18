require_relative "rename_podcasts"

namespace :podcasts do
  def podcast_renamer(dry_run:)
    FileRenamer::PodReName.new(
      directory: ENV.fetch("DIR", "."),
      dry_run: dry_run,
      only_hashed: ENV.fetch("ONLY_HASHED", "true") != "false",
      format: ENV.fetch("FORMAT", "album-title")
    )
  end

  desc "Preview podcast renames (safe: changes nothing)"
  task :preview do
    podcast_renamer(dry_run: true).start_job
  end

  desc "Rename podcast MP3 files"
  task :rename do
    podcast_renamer(dry_run: false).start_job
  end
end