class Rabbix::UsersController < Rabbix::ApplicationController
  before_action :set_user, except: [ :index ]

  def index
    @sort_column, @sort_direction = User.admin_order(params[:order])
    @users = User.search(params[:name], params[:order], params[:page])
  end

  def update_user
  end

  def edit_staff_restrict
  end

  def update_staff_restrict
    unless @user.update( params.require( :user ).permit( :staff_restrict ) )
      flash.now[:alert] = t('alert.cant_save')
      render 'show_alert', locals: { form_name: "edit_user_#{ @user.id }", render_file: "staff_restrict_form" }
    else
      flash.now[:notice] = t('notice.update', model_name: f( User, :staff_restrict ))
    end
  end

  def edit_expires
  end

  def update_expires
    @user.attributes = params.require( :user ).permit( :expires_at )
    if @user.valid?
      @user.update_attribute( :expires_at, @user.expires_at.try( :end_of_month ) )
      flash.now[:notice] = t('notice.update', model_name: f( User, :expires_at ))
    else
      flash.now[:alert] = t('alert.cant_save')
      render 'show_alert', locals: { form_name: "expires_form_#{ @user.id }", render_file: "expires_form" }
    end
  end

  private

  def set_user
    @user = User.with_activity_counts.find(params[:id])
  end
end
