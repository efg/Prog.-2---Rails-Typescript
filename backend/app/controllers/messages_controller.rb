# Serves the seeded sample messages as JSON for the frontend.
class MessagesController < ApplicationController
  # GET /messages
  def index
    render json: Message.order(:id).as_json(only: %i[id key title body author created_at updated_at])
  end
end
