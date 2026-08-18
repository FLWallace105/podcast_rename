require "mp3info"
require "fileutils"

module FileRenamer
  class PodReName
    DEFAULT_FORMAT = "album-title"

    def initialize(directory: ".", dry_run: true, only_hashed: true, format: DEFAULT_FORMAT)
      @directory   = File.expand_path(directory)
      @dry_run     = dry_run
      @only_hashed = only_hashed
      @format      = format
    end

    def start_job
      files = Dir.glob(File.join(@directory, "*.mp3")).sort

      if files.empty?
        puts "No MP3 files found in #{@directory}"
        return
      end

      puts "Directory: #{@directory}"
      puts "Mode: #{@dry_run ? 'PREVIEW (no files will be changed)' : 'RENAME'}"
      puts "Format: #{@format}"
      puts "Only opaque/hash filenames: #{@only_hashed}"
      puts

      files.each { |path| process_file(path) }
    end

    private

    def process_file(path)
      filename = File.basename(path)

      if @only_hashed && !opaque_gpodder_filename?(filename)
        puts "KEEP: #{filename}"
        return
      end

      Mp3Info.open(path) do |mp3|
        title  = clean_component(mp3.tag.title)
        artist = clean_component(mp3.tag.artist)
        album  = clean_component(mp3.tag.album)

        if blank?(title)
          puts "SKIP: #{filename} -- no title tag"
          return
        end

        new_filename = build_filename(title: title, artist: artist, album: album)
        destination = File.join(@directory, new_filename)

        if path == destination
          puts "OK:   #{filename}"
          return
        end

        if File.exist?(destination)
          puts "SKIP: #{filename}"
          puts "      destination already exists: #{new_filename}"
          return
        end

        if @dry_run
          puts "PREVIEW: #{filename}"
          puts "      -> #{new_filename}"
        else
          FileUtils.mv(path, destination)
          puts "RENAMED: #{filename}"
          puts "      -> #{new_filename}"
        end
      end
    rescue StandardError => e
      warn "ERROR: #{filename}: #{e.class}: #{e.message}"
    end

    # gPodder often stores downloads using hexadecimal IDs such as:
    # a9188f5056850caebd22f8b8b38ae15f.mp3
    # Keeping this check on by default prevents already-readable filenames
    # such as Effectively Wild or Late Night Linux episodes from being touched.
    def opaque_gpodder_filename?(filename)
      stem = File.basename(filename, File.extname(filename))
      stem.match?(/\A[0-9a-f]{24,64}\z/i)
    end

    def build_filename(title:, artist:, album:)
      base = case @format
             when "title"
               title
             when "artist-title"
               join_nonblank(artist, title)
             when "album-title"
               join_nonblank(album || artist, title)
             else
               raise ArgumentError,
                     "Unknown FORMAT=#{@format.inspect}; use title, artist-title, or album-title"
             end

      # Leave room for the .mp3 extension and avoid absurdly long names.
      "#{truncate(base, 220)}.mp3"
    end

    def join_nonblank(prefix, title)
      blank?(prefix) ? title : "#{prefix} - #{title}"
    end

    def clean_component(text)
      return nil if text.nil?

      cleaned = text
        .encode("UTF-8", invalid: :replace, undef: :replace, replace: "")
        .strip
        .gsub(/[\x00-\x1f\x7f]/, " ")
        .gsub(/[\\\/]/, " - ")
        .gsub(/:/, " - ")
        .gsub(/[?*\"<>|]/, "")
        .gsub(/\s+/, " ")
        .gsub(/\A[. ]+|[. ]+\z/, "")

      cleaned.empty? ? nil : cleaned
    end

    def truncate(text, max_bytes)
      return text if text.bytesize <= max_bytes

      result = +""
      text.each_char do |char|
        break if result.bytesize + char.bytesize > max_bytes - 3
        result << char
      end
      "#{result.rstrip}..."
    end

    def blank?(value)
      value.nil? || value.empty?
    end
  end
end
