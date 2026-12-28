# frozen_string_literal: true

module EventSourcery
  module EventProcessing
    # Runs each event stream processor in its own forked child process, and
    # shuts them all down when the parent process receives `TERM` or `INT`.
    #
    # Disconnect any database connections before calling {#start!}, so that
    # child processes don't share them.
    class ESPRunner
      # @param event_processors [Array<EventStreamProcessor>] the processors to
      #   run
      # @param event_source [EventStore::EventSource] the event source the
      #   processors subscribe to
      # @param max_seconds_for_processes_to_terminate [Numeric] how long to wait
      #   after sending `TERM` before sending `KILL` to the remaining processes
      # @param shutdown_requested [Boolean] Optional. Start in the shut-down
      #   state.
      # @param after_fork [Proc] Optional. Called with each processor in its
      #   child process, before it starts.
      # @param after_subprocess_termination [Proc] Optional. Called with the
      #   `processor:`, `runner:` and `exit_status:` of each child process that
      #   ends.
      # @param logger [Logger] the logger to write to
      def initialize(event_processors:,
                     event_source:,
                     max_seconds_for_processes_to_terminate: 30,
                     shutdown_requested: false,
                     after_fork: nil,
                     after_subprocess_termination: nil,
                     logger: EventSourcery.logger)
        @event_processors = event_processors
        @event_source = event_source
        @pids = {}
        @max_seconds_for_processes_to_terminate = max_seconds_for_processes_to_terminate
        @shutdown_requested = shutdown_requested
        @exit_status = true
        @after_fork = after_fork
        @after_subprocess_termination = after_subprocess_termination
        @logger = logger
      end

      # Starts each event stream processor in a new child process, waits for a
      # shutdown request, then stops the child processes.
      #
      # This blocks until every child process has ended, then exits the current
      # process: successfully only if every child process exited successfully.
      def start!
        with_logging do
          start_processes
          listen_for_shutdown_signals
          while_waiting_for_shutdown do
            record_terminated_processes
          end
          terminate_remaining_processes
          record_terminated_processes until all_processes_terminated? || waited_long_enough?
          kill_remaining_processes
          record_terminated_processes until all_processes_terminated?
        end
        exit_indicating_status_of_processes
      end

      # Starts the given event stream processor in a new child process. Use it
      # from `after_subprocess_termination` to restart a processor.
      #
      # @param event_processor [EventStreamProcessor] the processor to start
      def start_processor(event_processor)
        process = ESPProcess.new(
          event_processor: event_processor,
          event_source: @event_source,
          after_fork: @after_fork
        )
        pid = Process.fork { process.start }
        @pids[pid] = event_processor
      end

      # Requests a shutdown. {#start!} notices within a second and stops the
      # child processes.
      def shutdown
        @shutdown_requested = true
      end

      # @return [Boolean] whether a shutdown has been requested
      def shutdown_requested?
        @shutdown_requested
      end

      private

      attr_reader :logger

      def with_logging
        logger.info('ESPRunner: Forking processes')
        yield
        logger.info('ESPRunner: Processes shut down')
      end

      def start_processes
        @event_processors.each(&method(:start_processor))
      end

      def listen_for_shutdown_signals
        %i[TERM INT].each do |signal|
          Signal.trap(signal) { shutdown }
        end
      end

      def while_waiting_for_shutdown
        loop do
          yield
          break if shutdown_requested?

          sleep(1)
        end
      end

      def terminate_remaining_processes
        send_signal_to_remaining_processes(:TERM)
      end

      def kill_remaining_processes
        send_signal_to_remaining_processes(:KILL)
      end

      def send_signal_to_remaining_processes(signal)
        return if all_processes_terminated?

        logger.info("ESPRunner: Sending #{signal} to [#{@pids.values.map(&:processor_name).join(', ')}]")
        Process.kill(signal, *@pids.keys)
      rescue Errno::ESRCH
        record_terminated_processes
        retry
      end

      def record_terminated_processes
        until all_processes_terminated? || (pid, status = Process.wait2(-1, Process::WNOHANG)).nil?
          event_processor = @pids.delete(pid)
          logger.info("ESPRunner: Process #{event_processor&.processor_name || pid} " \
                      "terminated with exit status: #{status.exitstatus.inspect}")
          next unless event_processor

          @exit_status &&= !!status.success?
          @after_subprocess_termination&.call(processor: event_processor, runner: self, exit_status: status.exitstatus)
        end
      end

      def all_processes_terminated?
        @pids.empty?
      end

      def waited_long_enough?
        @timeout ||= Time.now + @max_seconds_for_processes_to_terminate
        Time.now >= @timeout
      end

      def exit_indicating_status_of_processes
        Process.exit(@exit_status)
      end
    end
  end
end
