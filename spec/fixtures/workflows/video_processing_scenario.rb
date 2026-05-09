# frozen_string_literal: true
class VideoProcessingScenario < RigidWorkflow::Workflow
  class AnalyzeVideoActivity < RigidWorkflow::Activity
    def perform(video_id:, **)
      { duration: 120, resolution: "1920x1080", video_id: video_id }
    end
  end

  class TranscodeActivity < RigidWorkflow::Activity
    def perform(video_id:, preset:, **)
      {
        preset: preset,
        url: "https://cdn.example.com/#{video_id}/#{preset}.mp4"
      }
    end
  end

  class GenerateThumbnailActivity < RigidWorkflow::Activity
    def perform(video_id:, timestamp:, **)
      {
        url:
          "https://cdn.example.com/#{video_id}/thumb_#{timestamp.gsub(/[:%]/, "")}.jpg"
      }
    end
  end

  class UpdateRecordActivity < RigidWorkflow::Activity
    def perform(video_id:, status:, **)
      { updated: true, video_id: video_id, status: status }
    end
  end

  def run
    video_id = @params[:video_id] || "vid-default"

    step :extract_metadata, AnalyzeVideoActivity, input: { video_id: video_id }

    parallel :transcode_qualities do
      step :transcode_1080p,
           TranscodeActivity,
           input: {
             video_id: video_id,
             preset: "1080p"
           }
      step :transcode_720p,
           TranscodeActivity,
           input: {
             video_id: video_id,
             preset: "720p"
           }
      step :transcode_480p,
           TranscodeActivity,
           input: {
             video_id: video_id,
             preset: "480p"
           }
    end

    parallel :generate_thumbnails do
      step :thumb_0,
           GenerateThumbnailActivity,
           input: {
             video_id: video_id,
             timestamp: "00:00:05"
           }
      step :thumb_25,
           GenerateThumbnailActivity,
           input: {
             video_id: video_id,
             timestamp: "25%"
           }
      step :thumb_50,
           GenerateThumbnailActivity,
           input: {
             video_id: video_id,
             timestamp: "50%"
           }
      step :thumb_75,
           GenerateThumbnailActivity,
           input: {
             video_id: video_id,
             timestamp: "75%"
           }
    end

    step :update_record,
         UpdateRecordActivity,
         input: {
           video_id: video_id,
           status: "ready"
         }
  end
end
