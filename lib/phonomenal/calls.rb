# frozen_string_literal: true

module Phonomenal
  Calls = Struct.new(:client) do
    def create(body, session_id: nil)
      url = session_id.nil? ? client.url_for("/calls") : client.url_for("/sessions/#{session_id}/calls")
      Phonomenal::Response.new(client.post(url, body: body.to_json))
    end

    # The call's transfers and AI handoffs to agents, oldest first
    def transfers(call_id)
      Phonomenal::Response.new(client.get(client.url_for("calls/#{call_id}/transfers")))
    end
  end
end
