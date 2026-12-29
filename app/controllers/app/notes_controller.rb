class App::NotesController < App::BaseController
  include Pagy::Method

  before_action :require_notes
  before_action :require_notes_switched_on, only: :create
  before_action :set_note, only: [ :edit, :update, :destroy ]

  rescue_from Pagy::RangeError, with: -> { redirect_to app_notes_path }

  def index
    @note = @blog.notes.new
    load_notes
  end

  def create
    @note = @blog.notes.new(note_params)

    if @note.save
      redirect_to app_notes_path, notice: "Note shared"
    else
      load_notes
      render :index, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @note.update(note_params)
      redirect_to app_notes_path
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @note.destroy!
    redirect_to app_notes_path, notice: "Note deleted"
  end

  private

    def require_notes
      redirect_to app_root_path unless current_features.enabled?(:notes)
    end

    def require_notes_switched_on
      redirect_to app_notes_path unless @blog.accepts_notes?
    end

    def set_note
      @note = @blog.notes.find_by!(token: params[:token])
    end

    def load_notes
      @pagy, @notes = pagy(@blog.notes.latest_first, limit: 30)
    end

    def note_params
      params.require(:note).permit(:text)
    end
end
