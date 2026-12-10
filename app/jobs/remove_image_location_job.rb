# Rewrites an uploaded photo without its GPS coordinates. exiftool edits the
# metadata only, so the image itself is not re-encoded.
class RemoveImageLocationJob < ApplicationJob
  class UnwritableImage < StandardError; end

  CONTENT_TYPES = %w[ image/jpeg image/jpg image/png image/webp ].freeze

  # Reads stdin and writes stdout, so exiftool goes by the bytes rather than a filename that may not match them
  REMOVE_GPS = %w[ exiftool -quiet -ignoreMinorErrors -gps:all= -xmp:gps*= -o - - ].freeze
  REBUILD_METADATA = %w[ exiftool -quiet -all= -tagsfromfile @ -all:all -unsafe -icc_profile -o - - ].freeze

  queue_as :low

  discard_on ActiveJob::DeserializationError, ActiveStorage::FileNotFoundError
  discard_on(UnwritableImage) { |job, error| Sentry.capture_exception(error, extra: { blob_id: job.arguments.first.id }) if Sentry.initialized? }

  def perform(blob)
    return unless blob.content_type.in?(CONTENT_TYPES)

    original = blob.download
    stripped = remove_gps(original)
    return if stripped == original

    blob.upload StringIO.new(stripped), identify: false
    blob.save!
  end

  private

    def remove_gps(image)
      exiftool REMOVE_GPS, image
    rescue UnwritableImage
      exiftool REMOVE_GPS, exiftool(REBUILD_METADATA, image)
    end

    def exiftool(command, image)
      output, error, status = Open3.capture3(*command, stdin_data: image, binmode: true)
      status.success? ? output : raise(UnwritableImage, error.strip)
    end
end
