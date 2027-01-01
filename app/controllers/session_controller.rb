class SessionController < ApplicationController
  before_action :require_login, except: [:new, :create, :download_ryohikitei]

  def new
    pending = session[:mobile_login]
    return unless pending && respond_to?(:oauth_authorization_path, true)

    if pending['until'] > Time.current.to_i
      response.headers['Cache-Control'] = 'no-store'
      response.headers['Referrer-Policy'] = 'strict-origin'
      response.headers['Content-Security-Policy'] = "default-src 'none'; style-src 'self'; frame-ancestors 'none'; base-uri 'none'"
      render :mobile_login, layout: false
    else
      session.delete(:mobile_login)
    end
  end

  def create
    pending = session[:mobile_login]
    if login(params[:login], params[:password])
      session.delete(:mobile_login)
      if pending && pending['until'] > Time.current.to_i
        return redirect_to oauth_authorization_path(pending['fields']) if respond_to?(:oauth_authorization_path, true)
      end
      redirect_to schedules_path, notice: t('notice.login_successfull')
    else
      flash[:alert] = t('alert.failer_login')
      redirect_to root_path
    end
  end

  def destroy
    logout
    redirect_to root_path, notice: t('notice.logged_out')
  end

  def menu
    @companies = current_user.companies
    @company = @companies.find( params[ :company_id ] ) if params[ :company_id ]

    render layout: nil
  end

  def download_ryohikitei
    filepath = File.join(Rails.root, 'public', 'ryohikitei_sample.pdf')
    stat = File::stat(filepath)
    send_file(filepath, filename: '旅費規定サンプル.pdf', length: stat.size)
  end
end
