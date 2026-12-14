class Zakah::HawlController < ApplicationController
  include ZakahFeatureGuardable

  MEANINGS = %w[already_paid correct new_hawl].freeze

  def edit
    @setting = zakah_setting
    @removable = removable?
  end

  # Saves the user's start of their current zakah year. A malformed or
  # future date is refused. A date that reaches back over an ended zakah
  # year, or any date once a year is recorded or has ended under the
  # current start, is saved only with its meaning, through
  # Zakah::YearRecorder; with none, the form asks for it. An empty date
  # removes the start only while no zakah year has ended. A date saved or
  # removed with no meaning is checked again under the lock on the user's
  # setting row. With preview_digest, only the correction of a date is
  # saved; any other answer, or an empty date, shows the form again. A
  # refusal or a question creates no setting row
  # (docs/design-zakah/completed-years.md).
  def update
    @setting = ZakahSetting.new(user_id: Current.user.id, hawl_start_on: hawl_params.fetch(:hawl_start_on))
    return render_form if @setting.invalid?

    start_on = @setting.hawl_start_on
    @meaning = params[:meaning].presence_in(MEANINGS)
    @latest_anniversary = recorder.latest_anniversary(start_on) if start_on
    return render_form if params[:preview_digest].present? && !(start_on && @meaning == "correct")
    return remove_start unless start_on
    return answer(start_on) if @meaning
    return render_form if @latest_anniversary != start_on || year_ended? || !saved_start?(start_on)

    redirect_to zakah_path, notice: t(".saved")
  end

  private
    def hawl_params
      params.require(:zakah_setting).permit(:hawl_start_on)
    end

    def recorder = @recorder ||= Zakah::YearRecorder.new(Current.user)

    # Whether a zakah year has ended: one is recorded, or one has ended
    # under the current start and has no row yet.
    def year_ended?
      return @year_ended if defined?(@year_ended)

      @year_ended = Zakah::Report.new(Current.user).years.any?
    end

    def removable? = !year_ended?

    # Saves start_on as the user's confirmed start, or removes the start when
    # it is nil, holding the lock the recorder takes on the user's setting
    # row (created first if missing), unless the report read again under
    # that lock has a zakah year that has ended. Returns whether it saved.
    def saved_start?(start_on)
      ZakahSetting.transaction do
        setting = zakah_setting!
        setting.with_lock do
          @year_ended = Zakah::Report.new(Current.user.reload).years.any?
          !@year_ended && setting.confirm_hawl_start(start_on)
        end
      end
    end

    def remove_start
      @cant_remove = year_ended? || !saved_start?(nil)
      return render_form if @cant_remove

      redirect_to zakah_path, notice: t(".removed")
    end

    # Hands the date to the recorder with its meaning, and goes back to the
    # page once it is saved; else shows the form again with the correction's
    # preview, or why nothing was saved.
    def answer(start_on)
      @stop = case @meaning
      when "already_paid" then saved(recorder.already_paid(start_on)) { |start| t(".already_paid", date: helpers.format_date(start)) }
      when "new_hawl" then saved(recorder.start_new_hawl(start_on)) { t(".saved") }
      else correct(start_on)
      end
      render_form unless performed?
    end

    # "Correct my original date": its preview, or, with preview_digest, the
    # correction saved while a fresh preview has that digest.
    def correct(start_on)
      digest = params[:preview_digest].to_s
      answer = digest.present? ? recorder.apply_correction(start_on, digest) : recorder.preview_correction(start_on)
      return saved(answer) { t(".corrected") } unless answer.is_a?(Zakah::YearRecorder::Preview)

      @preview = answer
      @changed = digest.present?
      nil
    end

    # Redirects to the page with the block's notice unless the recorder's
    # answer is a Stop, which it returns.
    def saved(answer)
      return answer if answer.is_a?(Zakah::YearRecorder::Stop)

      redirect_to zakah_path, notice: yield(answer)
      nil
    end

    def render_form
      @removable = removable?
      render :edit, status: :unprocessable_entity
    end
end
