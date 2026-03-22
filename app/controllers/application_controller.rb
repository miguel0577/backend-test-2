class ApplicationController < ActionController::API
	rescue_from ActiveRecord::RecordNotFound, with: :render_record_not_found
	rescue_from ActionController::ParameterMissing, with: :render_parameter_missing

	private

	def render_success(data, status: :ok)
		render json: { data: data }, status: status
	end

	def render_error(errors, status: :unprocessable_entity)
		render json: { errors: Array(errors) }, status: status
	end

	def render_record_not_found(exception)
		model = exception.model.presence || 'Resource'
		render_error("#{model} not found", status: :not_found)
	end

	def render_parameter_missing(exception)
		render_error(exception.message, status: :unprocessable_entity)
	end
end
