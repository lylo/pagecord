class App::Settings::CustomCode::SnippetsController < App::BaseController
  before_action :require_snippets_feature
  before_action :require_subscription, only: %i[ new create update ]
  before_action :set_snippet, only: %i[ edit update destroy ]

  def new
    @snippet = @blog.snippets.build
  end

  def create
    @snippet = @blog.snippets.build(snippet_params)

    if @snippet.save
      redirect_to app_settings_custom_code_path, notice: "Snippet added"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @snippet.update(snippet_params)
      redirect_to app_settings_custom_code_path, notice: "Snippet updated"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @snippet.destroy
      redirect_to app_settings_custom_code_path, notice: "Snippet deleted"
    else
      redirect_to app_settings_custom_code_path, alert: @snippet.errors.full_messages.to_sentence
    end
  end

  private

    def require_snippets_feature
      redirect_to app_settings_custom_code_path unless current_features.enabled?(:snippets)
    end

    def require_subscription
      redirect_to app_settings_custom_code_path, alert: "Subscribe to use snippets" unless @blog.user.subscribed?
    end

    def set_snippet
      @snippet = @blog.snippets.find(params[:id])
    end

    def snippet_params
      params.expect(blog_snippet: [ :name, :html ])
    end
end
