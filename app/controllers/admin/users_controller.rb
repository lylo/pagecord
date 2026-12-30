class Admin::UsersController < Admin::BaseController
  include Pagy::Method

  def index
    @total_users = User.count

    users = User.left_outer_joins(:subscription)
                .includes(:subscription, :blogs)
                .order(created_at: :desc)

    users = search(users, params[:search].strip) if params[:search].present?

    if params[:status].present?
      case params[:status]
      when "paid"
        users = users.merge(Subscription.active_paid)
                     .reorder(Subscription.arel_table[:created_at].desc)
      when "supporter"
        users = users.merge(Subscription.active_paid.where(plan: :supporter))
                     .reorder(Subscription.arel_table[:created_at].desc)
      when "comped"
        users = users.where("subscriptions.plan = ?", "complimentary")
      when "churning"
        users = users.where.not(subscriptions: { cancelled_at: nil }).where("subscriptions.next_billed_at > ?", Time.current)
      end
    end

    @pagy, @users = pagy(users, limit: 15)
    @post_counts_by_blog_id = Post.where(blog_id: @users.flat_map { |user| user.blogs.map(&:id) }, is_page: false).group(:blog_id).count
  end

  def show
    @user = User.find(params[:id])
  end

  def new
    @user = User.new
    @user.blogs.build
  end

  def create
    @user = User.new(new_user_params)
    if @user.save
      AccountVerificationMailer.with(user: @user).verify.deliver_later
      redirect_to admin_user_path(@user), notice: "User was successfully created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    @user = User.find(params[:id])
    if @user.update(user_params)
      redirect_to admin_user_path(@user), notice: "User was successfully updated."
    else
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    user = User.kept.find(params[:id])
    reason = params[:spam] ? :spam : :admin_deleted

    DestroyUserJob.perform_now(user.id, reason: reason)

    redirect_back fallback_location: admin_users_path,
      notice: reason == :spam ? "User was marked as spam and discarded" : "User was successfully discarded"
  end

  private

    def search(users, query)
      field, value = query.split(":", 2).map(&:strip)
      exact = User.sanitize_sql_like(value.to_s)

      case field.downcase
      when "subdomain" then users.where(id: Blog.kept.where("blogs.subdomain ILIKE ?", exact).select(:user_id))
      when "domain" then users.where(id: Blog.kept.where("blogs.custom_domain ILIKE ?", exact).select(:user_id))
      when "email" then users.where("users.email ILIKE ?", exact)
      else
        pattern = "%#{User.sanitize_sql_like(query)}%"
        blog_user_ids = Blog.kept.where("blogs.subdomain ILIKE :pattern OR blogs.custom_domain ILIKE :pattern", pattern:).select(:user_id)

        users.where("users.email ILIKE :pattern OR subscriptions.paddle_customer_id ILIKE :pattern OR subscriptions.paddle_subscription_id ILIKE :pattern", pattern:)
             .or(users.where(id: blog_user_ids))
      end
    end

    def new_user_params
      params.require(:user).permit(:email, blogs_attributes: [ :subdomain ])
    end

    def user_params
      permitted = params.require(:user).permit(:trial_ends_at, features: [])
      permitted[:features] = permitted[:features].reject(&:blank?) if permitted[:features]
      permitted
    end
end
