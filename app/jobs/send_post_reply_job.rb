class SendPostReplyJob < ApplicationJob
  queue_as :default

  def perform(reply_id, ip = nil, user_agent = nil, referrer = nil)
    reply = Post::Reply.find_by(id: reply_id)
    return unless reply

    if reply.spam?(ip: ip, user_agent: user_agent, referrer: referrer)
      Rails.logger.info("[SendPostReplyJob] Spam detected, destroying reply #{reply.id}")
      reply.destroy!
      return
    end

    ReplyMailer.with(reply: reply).new_reply.deliver_now

    # Don't store the email for longer than is necessary
    reply.destroy!
  end
end
