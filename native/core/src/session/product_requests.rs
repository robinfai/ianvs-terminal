use super::*;
use std::path::Path;

const MAX_SFTP_PATH_BYTES: usize = 4096;
const MAX_LOCAL_TRANSFER_PATH_BYTES: usize = 4096;

fn live_screen_snapshot(terminal: &Terminal) -> serde_json::Value {
    let alternate = terminal.is_alt_screen_active();
    let grid = if alternate {
        terminal.alt_grid()
    } else {
        terminal.grid()
    };
    let (columns, rows) = terminal.size();
    // Read the active buffer, independent of scrolling and folded blocks.
    // Snapshot reads do not consume damage or mutate the user's viewport.
    let lines: Vec<String> = (0..rows.min(512))
        .filter_map(|row| grid.row(row))
        .map(|line| {
            par_term_emu_core_rust::terminal::cells_to_text(line)
                .trim_end()
                .to_owned()
        })
        .collect();
    serde_json::json!({
        "text": lines.join("\n"), "rows": rows, "columns": columns,
        "alternateScreen": alternate,
        "applicationCursor": terminal.application_cursor(),
        "cursorRow": terminal.cursor().row, "cursorColumn": terminal.cursor().col,
    })
}

pub(super) fn valid_sftp_path(path: &str) -> bool {
    !path.is_empty()
        && path.len() <= MAX_SFTP_PATH_BYTES
        && path.starts_with('/')
        && !path.contains('\0')
}

fn valid_local_transfer_path(path: &str) -> bool {
    !path.is_empty()
        && path.len() <= MAX_LOCAL_TRANSFER_PATH_BYTES
        && !path.contains('\0')
        && Path::new(path).is_absolute()
}

fn sftp_context(request: &serde_json::Value) -> Result<String, SessionError> {
    match request.get("contextId") {
        None => Ok("root".into()),
        Some(serde_json::Value::String(id))
            if !id.is_empty()
                && id.len() <= 85
                && id
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'@') =>
        {
            Ok(id.clone())
        }
        _ => Err(SessionError::Sftp("invalid SSH shell context".into())),
    }
}

fn remote_composer_state(session: &TerminalSession) -> Option<serde_json::Value> {
    session
        .remote_composer
        .lock()
        .as_ref()
        .and_then(|bridge| bridge.snapshot())
}

fn composer_receipt(session: &TerminalSession, state: &mut serde_json::Value) {
    let receipt = match *session.composer_submission_remote.lock() {
        Some(true) => session.remote_composer.lock().as_ref().map(|b| b.receipt()),
        Some(false) => session
            .composer_bridge
            .lock()
            .as_ref()
            .map(|b| b.snapshot()),
        None => None,
    };
    if let Some(receipt) = receipt {
        state["submissionId"] = receipt["submissionId"].clone();
        state["outcome"] = receipt["outcome"].clone();
    }
}

pub fn request_session(
    session_id: u64,
    operation: &str,
    request: &serde_json::Value,
) -> Result<Option<String>, SessionError> {
    if !request.is_object() {
        return Ok(None);
    }

    match operation {
        "terminal.observe_output" => {
            if request.as_object().is_none_or(|map| map.len() != 1) {
                return Ok(None);
            }
            let Some(enabled) = request["enabled"].as_bool() else {
                return Ok(None);
            };
            let session = STORE.get(session_id)?;
            if session.is_replay && enabled {
                return Ok(None);
            }
            let subscription = session.output_observer.lock().set_enabled(enabled);
            request_json_response(
                serde_json::json!({"enabled": enabled, "subscription": subscription.to_string()}),
            )
        }
        "terminal.live_screen" => {
            let session = STORE.get(session_id)?;
            let state = session.state.lock();
            request_json_response(live_screen_snapshot(&state.terminal))
        }
        "terminal.command_blocks" => {
            let session = STORE.get(session_id)?;
            let state = session.state.lock();
            request_json_response(command_blocks::snapshot(&state.terminal, request))
        }
        "completion.query" => {
            let session = STORE.get(session_id)?;
            let Ok(query) =
                serde_json::from_value::<ianvs_completion_core::CompletionQuery>(request.clone())
            else {
                return Ok(None);
            };
            if query.target_id != session_id.to_string() {
                return Ok(None);
            }
            let aliases = if remote_composer_state(&session).is_some() {
                vec![]
            } else {
                session
                    .composer_bridge
                    .lock()
                    .as_ref()
                    .map_or_else(Vec::new, |bridge| bridge.aliases())
            };
            let Ok(batch) = ianvs_completion_core::query_with_aliases(query, &aliases) else {
                return Ok(None);
            };
            request_json_response(serde_json::to_value(batch).expect("completion serialization"))
        }
        "composer.state" => {
            if !request.as_object().is_some_and(|o| o.is_empty()) {
                return Ok(None);
            }
            let session = STORE.get(session_id)?;
            let _composer_gate = session.composer_input_gate.lock();
            if let Some(mut state) = remote_composer_state(&session) {
                composer_receipt(&session, &mut state);
                return request_json_response(state);
            }
            let bridge = session.composer_bridge.lock();
            let mut value = bridge.as_ref().map_or_else(|| serde_json::json!({"state":"draft","lease":null,"cwd":"","dialect":"generic","submissionId":null,"outcome":"none"}), |b| b.snapshot());
            value["contextId"] = serde_json::json!("root");
            value["transport"] = serde_json::json!("local");
            if bridge.as_ref().is_some_and(|b| b.take_wakeup()) {
                session.write_non_zmodem_ordered(&[0], true, false)?;
            }
            drop(bridge);
            composer_receipt(&session, &mut value);
            request_json_response(value)
        }
        "completion.local_start" => {
            let Ok(start) =
                serde_json::from_value::<crate::completion_host::Start>(request.clone())
            else {
                return Ok(None);
            };
            if start.query.target_id != session_id.to_string() || start.query.validate().is_err() {
                return Ok(None);
            }
            let session = STORE.get(session_id)?;
            if remote_composer_state(&session).is_some() {
                return request_json_response(serde_json::json!({"status":"denied"}));
            }
            let state = session
                .composer_bridge
                .lock()
                .as_ref()
                .map(|b| b.snapshot());
            let state = state.as_ref();
            if state.and_then(|s| s["state"].as_str()) != Some("ready")
                || state.and_then(|s| s["lease"].as_str()) != Some(start.lease.as_str())
            {
                return request_json_response(serde_json::json!({"status":"denied"}));
            }
            let Some(cwd) = state
                .and_then(|s| s["cwd"].as_str())
                .filter(|s| !s.is_empty())
            else {
                return Ok(None);
            };
            let home = state
                .and_then(|s| s["home"].as_str())
                .filter(|path| path.starts_with('/'))
                .map(std::path::PathBuf::from);
            let response = session
                .local_completions
                .lock()
                .start(start, cwd.into(), home);
            request_json_response(response)
        }
        "completion.local_poll" | "completion.local_cancel" => {
            let Ok(job) =
                serde_json::from_value::<crate::completion_host::JobRequest>(request.clone())
            else {
                return Ok(None);
            };
            if job.job_id.len() > 20 || job.job_id.parse::<u64>().is_err() {
                return Ok(None);
            }
            let session = STORE.get(session_id)?;
            let response = if operation == "completion.local_cancel" {
                session.local_completions.lock().cancel(&job.job_id)
            } else {
                let state = if remote_composer_state(&session).is_some() {
                    None
                } else {
                    session
                        .composer_bridge
                        .lock()
                        .as_ref()
                        .map(|b| b.snapshot())
                };
                let lease = state
                    .as_ref()
                    .filter(|s| s["state"] == "ready")
                    .and_then(|s| s["lease"].as_str());
                session.local_completions.lock().poll(&job.job_id, lease)
            };
            request_json_response(response)
        }
        "composer.submit" => {
            let Ok(submit) =
                serde_json::from_value::<crate::composer_bridge::Submit>(request.clone())
            else {
                return Ok(None);
            };
            let session = STORE.get(session_id)?;
            let _composer_gate = session.composer_input_gate.lock();
            let remote = session.remote_composer.lock().clone();
            if let Some(remote) =
                remote.filter(|r| submit.lease.starts_with("remote.") || r.snapshot().is_some())
            {
                // A local `ssh` command can enter its child before the UI polls
                // the acceptance receipt. Report that receipt without ever
                // granting the parent's lease to the child.
                if !submit.lease.starts_with("remote.") {
                    if let Some(local) = session
                        .composer_bridge
                        .lock()
                        .as_ref()
                        .map(|b| b.snapshot())
                        && local["submissionId"].as_str() == Some(&submit.submission_id)
                    {
                        return request_json_response(
                            serde_json::json!({"outcome":local["outcome"]}),
                        );
                    }
                    return request_json_response(serde_json::json!({"outcome":"rejected"}));
                }
                let (response, wire) = remote.submit(submit);
                if let Some(wire) = wire {
                    *session.composer_submission_remote.lock() = Some(true);
                    if let Err(error) = session.write_non_zmodem_ordered(&wire, false, false) {
                        remote.invalidate();
                        return Err(error);
                    }
                }
                return request_json_response(response);
            }
            let bridge = session.composer_bridge.lock();
            let response = bridge.as_ref().map_or_else(
                || serde_json::json!({"outcome":"rejected"}),
                |b| b.submit(submit),
            );
            if response["outcome"] == "pending" {
                *session.composer_submission_remote.lock() = Some(false);
            }
            request_json_response(response)
        }
        "composer.receipt" => {
            let Some(id) = request["submissionId"].as_str().filter(|id| {
                !id.is_empty()
                    && id.len() <= 80
                    && id.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-')
            }) else {
                return Ok(None);
            };
            let session = STORE.get(session_id)?;
            let local = session
                .composer_bridge
                .lock()
                .as_ref()
                .and_then(|b| b.receipt_for(id));
            let remote = session
                .remote_composer
                .lock()
                .as_ref()
                .and_then(|b| b.receipt_for(id));
            let outcome = local.or(remote).unwrap_or_else(|| "unknown".into());
            let state = session.state.lock();
            // Terminal metadata is evidence, not an input capability. A block
            // reference also requires the independent adapter's acceptance.
            let block = (outcome == "accepted")
                .then(|| {
                    state.terminal.get_zones().iter().find(|z| {
                        z.zone_type == par_term_emu_core_rust::zone::ZoneType::Output
                            && z.submission_id.as_deref() == Some(id)
                    })
                })
                .flatten();
            request_json_response(serde_json::json!({"submissionId":id, "outcome":outcome,
                "blockId":block.map(command_blocks::identity),
                "running":block.map(|z| z.is_open()), "exitCode":block.and_then(|z| z.exit_code)}))
        }
        "terminal.sampled_recording_start"
        | "terminal.sampled_recording_status"
        | "terminal.sampled_recording_stop"
        | "terminal.sampled_recording_release" => request_json_response(
            sampled_recording_requests::request(session_id, operation, request),
        ),
        "ssh.sftp.list_directory_start" => {
            let Some(path) = request
                .get("path")
                .and_then(serde_json::Value::as_str)
                .filter(|path| valid_sftp_path(path))
            else {
                return Ok(None);
            };
            let job_id = STORE
                .get(session_id)?
                .start_sftp_directory_listing(path.to_string(), sftp_context(request)?)?;
            request_json_response(serde_json::json!({
                "jobId": job_id.to_string(),
            }))
        }
        "ssh.sftp.list_directory_poll" => {
            let Some(job_id) = request
                .get("jobId")
                .and_then(serde_json::Value::as_str)
                .filter(|value| !value.is_empty() && value.len() <= 20)
                .and_then(|value| value.parse::<u64>().ok())
                .filter(|value| *value > 0)
            else {
                return Ok(None);
            };
            let response = STORE.get(session_id)?.poll_sftp_directory_listing(job_id)?;
            request_json_response(response)
        }
        "ssh.sftp.list_directory_cancel" => {
            let Some(job_id) = request
                .get("jobId")
                .and_then(serde_json::Value::as_str)
                .filter(|value| !value.is_empty() && value.len() <= 20)
                .and_then(|value| value.parse::<u64>().ok())
                .filter(|value| *value > 0)
            else {
                return Ok(None);
            };
            let cancelled = STORE.get(session_id)?.cancel_sftp_directory_listing(job_id);
            request_json_response(serde_json::json!({ "cancelled": cancelled }))
        }
        "ssh.sftp.operation_start" => {
            let action = request.get("action").and_then(serde_json::Value::as_str);
            let remote_path = request
                .get("remotePath")
                .and_then(serde_json::Value::as_str)
                .filter(|path| valid_sftp_path(path));
            let operation = match (action, remote_path) {
                (Some("download_file"), Some(remote_path)) => {
                    let Some(local_path) = request
                        .get("localPath")
                        .and_then(serde_json::Value::as_str)
                        .filter(|path| valid_local_transfer_path(path))
                    else {
                        return Ok(None);
                    };
                    crate::ssh::SftpOperation::DownloadFile {
                        remote_path: remote_path.to_string(),
                        local_path: local_path.to_string(),
                    }
                }
                (Some("upload_file"), Some(remote_path)) => {
                    let Some(local_path) = request
                        .get("localPath")
                        .and_then(serde_json::Value::as_str)
                        .filter(|path| valid_local_transfer_path(path))
                    else {
                        return Ok(None);
                    };
                    crate::ssh::SftpOperation::UploadFile {
                        local_path: local_path.to_string(),
                        remote_path: remote_path.to_string(),
                    }
                }
                (Some("create_directory"), Some(path)) => {
                    crate::ssh::SftpOperation::CreateDirectory {
                        path: path.to_string(),
                    }
                }
                (Some("rename_entry"), Some(path)) => {
                    let Some(destination) = request
                        .get("destinationPath")
                        .and_then(serde_json::Value::as_str)
                        .filter(|value| {
                            valid_sftp_path(value)
                                && std::path::Path::new(value).parent()
                                    == std::path::Path::new(path).parent()
                        })
                    else {
                        return Ok(None);
                    };
                    crate::ssh::SftpOperation::RenameEntry {
                        path: path.to_string(),
                        destination: destination.to_string(),
                    }
                }
                (Some("delete_entry"), Some(path)) => {
                    let Some(is_directory) = request
                        .get("isDirectory")
                        .and_then(serde_json::Value::as_bool)
                    else {
                        return Ok(None);
                    };
                    crate::ssh::SftpOperation::DeleteEntry {
                        path: path.to_string(),
                        is_directory,
                    }
                }
                _ => return Ok(None),
            };
            let job_id = STORE
                .get(session_id)?
                .start_sftp_operation(operation, sftp_context(request)?)?;
            request_json_response(serde_json::json!({ "jobId": job_id.to_string() }))
        }
        "ssh.sftp.operation_poll" => {
            let Some(job_id) = request
                .get("jobId")
                .and_then(serde_json::Value::as_str)
                .filter(|value| !value.is_empty() && value.len() <= 20)
                .and_then(|value| value.parse::<u64>().ok())
                .filter(|value| *value > 0)
            else {
                return Ok(None);
            };
            let response = STORE.get(session_id)?.poll_sftp_operation(job_id)?;
            request_json_response(response)
        }
        "ssh.sftp.operation_cancel" => {
            let Some(job_id) = request
                .get("jobId")
                .and_then(serde_json::Value::as_str)
                .filter(|value| !value.is_empty() && value.len() <= 20)
                .and_then(|value| value.parse::<u64>().ok())
                .filter(|value| *value > 0)
            else {
                return Ok(None);
            };
            let cancelled = STORE.get(session_id)?.cancel_sftp_operation(job_id);
            request_json_response(serde_json::json!({ "cancelled": cancelled }))
        }
        "ssh.auth_response" => {
            let challenge_id = request
                .get("challengeId")
                .and_then(serde_json::Value::as_u64)
                .or_else(|| {
                    request
                        .get("challengeId")
                        .and_then(serde_json::Value::as_str)
                        .and_then(|value| value.parse().ok())
                });
            let cancel = request
                .get("cancel")
                .and_then(serde_json::Value::as_bool)
                .unwrap_or(false);
            let responses = request
                .get("responses")
                .and_then(serde_json::Value::as_array)
                .filter(|responses| responses.len() <= 32)
                .and_then(|responses| {
                    responses
                        .iter()
                        .map(|response| {
                            response
                                .as_str()
                                .filter(|response| {
                                    response.len() <= 64 * 1024 && !response.contains('\0')
                                })
                                .map(str::to_string)
                        })
                        .collect::<Option<Vec<_>>>()
                });
            let Some(challenge_id) = challenge_id else {
                return Ok(None);
            };
            let session = STORE.get(session_id)?;
            let accepted = if cancel {
                session.cancel_ssh_auth(challenge_id)
            } else if let Some(responses) = responses {
                session.respond_ssh_auth(challenge_id, responses)
            } else {
                return Ok(None);
            };
            request_json_response(serde_json::json!({ "accepted": accepted }))
        }
        "ssh.host_key_response" => {
            let challenge_id = request
                .get("challengeId")
                .and_then(serde_json::Value::as_u64);
            let accept = request.get("accept").and_then(serde_json::Value::as_bool);
            let (Some(challenge_id), Some(accept)) = (challenge_id, accept) else {
                return Ok(None);
            };
            let session = STORE.get(session_id)?;
            let accepted = session.respond_ssh_host_key(challenge_id, accept);
            request_json_response(serde_json::json!({ "accepted": accepted }))
        }
        "terminal.recording_start" => {
            if request
                .get("schema_version")
                .and_then(serde_json::Value::as_u64)
                != Some(recording::RECORDING_SCHEMA_VERSION.into())
            {
                return invalid_recording_request("schema_version must be 1");
            }
            let Some(created_at_utc) = request
                .get("created_at_utc")
                .and_then(serde_json::Value::as_str)
                .filter(|value| !value.is_empty() && value.ends_with('Z'))
            else {
                return invalid_recording_request(
                    "created_at_utc must be a non-empty UTC timestamp",
                );
            };
            let Some(input_policy) = request
                .get("input_policy")
                .and_then(serde_json::Value::as_str)
                .and_then(RecordingInputPolicy::parse)
            else {
                return invalid_recording_request("input_policy must be record or redact");
            };
            let session = STORE.get(session_id)?;
            let mut recording = session.recording.lock();
            let state = session.state.lock();
            let (cols, rows) = state.terminal.size();
            let terminal_emulation = match session.emulation {
                TerminalEmulation::Xterm256 => "xterm256",
                TerminalEmulation::Vt220 => "vt220",
            };
            let initial_screen = recording_initial_screen(&state.terminal);
            let result = recording.start(
                session_id,
                created_at_utc.to_string(),
                input_policy,
                terminal_emulation,
                cols as u16,
                rows as u16,
                initial_screen,
            );
            drop(state);
            match result {
                Ok(started) => request_json_response(serde_json::json!({
                    "ok": true,
                    "max_events": started.max_events,
                    "max_payload_bytes": started.max_payload_bytes,
                })),
                Err(error) => recording_error_response(error),
            }
        }
        "terminal.recording_stop" => {
            let session = STORE.get(session_id)?;
            session.observe_child_exit()?;
            match session.recording.lock().stop() {
                Ok(recording_ndjson) => request_json_response(serde_json::json!({
                    "ok": true,
                    "recording_ndjson": recording_ndjson,
                })),
                Err(error) => recording_error_response(error),
            }
        }
        "terminal.recording_stop_prepare" => {
            let Some(handoff_directory) = request
                .get("handoff_directory")
                .and_then(serde_json::Value::as_str)
                .filter(|value| !value.is_empty() && value.len() <= 4096 && !value.contains('\0'))
            else {
                return invalid_recording_request(
                    "handoff_directory must be a bounded absolute path",
                );
            };
            let requested_job_id = match request.get("job_id") {
                Some(serde_json::Value::String(value))
                    if value.len() == 32
                        && value
                            .bytes()
                            .all(|byte| byte.is_ascii_digit() || (b'a'..=b'f').contains(&byte)) =>
                {
                    Some(value.as_str())
                }
                Some(_) => {
                    return invalid_recording_request(
                        "job_id must be 32 lowercase hexadecimal characters",
                    );
                }
                None => None,
            };
            let session = STORE.get(session_id)?;
            session.observe_child_exit()?;
            match session
                .recording
                .lock()
                .prepare_finalize(std::path::Path::new(handoff_directory), requested_job_id)
            {
                Ok(job) => request_json_response(serde_json::json!({
                    "ok": true,
                    "job_id": job.job_id,
                    "handoff_path": job.handoff_path,
                    "error_path": job.error_path,
                })),
                Err(error) => recording_error_response(error),
            }
        }
        "terminal.recording_finalize_status" => {
            let Some(job_id) = request
                .get("job_id")
                .and_then(serde_json::Value::as_str)
                .filter(|job_id| recording::valid_recording_finalize_job_id(job_id))
            else {
                return invalid_recording_request(
                    "job_id must be 32 lowercase hexadecimal characters",
                );
            };
            let Some(consume_terminal) = request
                .get("consume_terminal")
                .and_then(serde_json::Value::as_bool)
            else {
                return invalid_recording_request("consume_terminal must be a boolean");
            };
            let status = recording::recording_finalize_status(job_id, consume_terminal);
            let mut response = serde_json::json!({
                "ok": true,
                "state": match status {
                    RecordingFinalizeStatus::Running => "running",
                    RecordingFinalizeStatus::Ready => "ready",
                    RecordingFinalizeStatus::Failed(_) => "failed",
                    RecordingFinalizeStatus::Unknown => "unknown",
                },
            });
            if let RecordingFinalizeStatus::Failed(error) = status {
                response["error"] = serde_json::json!({
                    "code": error.code,
                    "message": error.message,
                });
            }
            request_json_response(response)
        }
        "terminal.recording_cancel" => {
            let session = STORE.get(session_id)?;
            match session.recording.lock().cancel() {
                Ok(()) => request_json_response(serde_json::json!({ "ok": true })),
                Err(error) => recording_error_response(error),
            }
        }
        "terminal.search_text" => {
            let query = request
                .get("query")
                .and_then(serde_json::Value::as_str)
                .unwrap_or_default();
            let mode = request.get("mode").and_then(serde_json::Value::as_str);
            search_session_with_mode(session_id, query, mode).map(Some)
        }
        "terminal.selection_text" => {
            let Some(selection) = request.get("selection") else {
                return Ok(None);
            };
            let mut selection = selection.clone();
            let serde_json::Value::Object(selection) = &mut selection else {
                return Ok(None);
            };
            selection.insert(
                "block".to_string(),
                serde_json::Value::Bool(
                    request
                        .get("block")
                        .and_then(serde_json::Value::as_bool)
                        .unwrap_or(false),
                ),
            );
            let request_json = serde_json::to_string(&selection)
                .map_err(|error| SessionError::Serialize(error.to_string()))?;
            let text = selection_text_session(session_id, &request_json)?;
            serde_json::to_string(&serde_json::json!({ "text": text }))
                .map(Some)
                .map_err(|error| SessionError::Serialize(error.to_string()))
        }
        "terminal.clear_scrollback" => clear_scrollback_session(session_id).map(Some),
        "terminal.clear_buffer" => clear_buffer_session(session_id).map(Some),
        "terminal.dismiss_osc99_notification" => {
            let Some(identifier) = request.get("id").and_then(serde_json::Value::as_str) else {
                return Ok(None);
            };
            let dismissed = STORE
                .get(session_id)?
                .dismiss_osc99_notification(identifier);
            serde_json::to_string(&serde_json::json!({ "dismissed": dismissed }))
                .map(Some)
                .map_err(|error| SessionError::Serialize(error.to_string()))
        }
        "terminal.set_block_folded" => {
            let Some(id) = request.get("id").and_then(serde_json::Value::as_str) else {
                return Ok(None);
            };
            let Some(folded) = request.get("folded").and_then(serde_json::Value::as_bool) else {
                return Ok(None);
            };
            let updated = STORE.get(session_id)?.set_block_folded(id, folded);
            serde_json::to_string(&serde_json::json!({ "updated": updated }))
                .map(Some)
                .map_err(|error| SessionError::Serialize(error.to_string()))
        }
        "terminal.set_block_rendered" => {
            let Some(id) = request.get("id").and_then(serde_json::Value::as_str) else {
                return Ok(None);
            };
            let Some(rendered) = request.get("rendered").and_then(serde_json::Value::as_bool)
            else {
                return Ok(None);
            };
            let updated = STORE.get(session_id)?.set_block_rendered(id, rendered);
            serde_json::to_string(&serde_json::json!({ "updated": updated }))
                .map(Some)
                .map_err(|error| SessionError::Serialize(error.to_string()))
        }
        "terminal.activate_iterm_button" => {
            let Some(id) = request.get("id").and_then(serde_json::Value::as_u64) else {
                return Ok(None);
            };
            let response = STORE.get(session_id)?.activate_iterm_button(id)?;
            serde_json::to_string(&response)
                .map(Some)
                .map_err(|error| SessionError::Serialize(error.to_string()))
        }
        "terminal.export_scrollback" => {
            let max_lines = scrollback_export_max_lines_from_request(request);
            export_scrollback_session(session_id, max_lines).map(Some)
        }
        "terminal.export_diagnostics" => {
            let max_samples = request
                .get("maxSamples")
                .or_else(|| request.get("max_samples"))
                .and_then(serde_json::Value::as_u64)
                .and_then(|value| usize::try_from(value).ok())
                .unwrap_or(RESOURCE_SAMPLE_CAPACITY)
                .min(RESOURCE_SAMPLE_CAPACITY);
            let include_content = request
                .get("includeContent")
                .or_else(|| request.get("include_content"))
                .and_then(serde_json::Value::as_bool)
                .unwrap_or(false);
            let redaction_mode = request
                .get("redactionMode")
                .or_else(|| request.get("redaction_mode"))
                .and_then(serde_json::Value::as_str)
                .unwrap_or("basic")
                .to_string();
            export_diagnostics_session(
                session_id,
                TerminalDiagnosticsRequest {
                    max_samples,
                    include_content,
                    redaction_mode,
                },
            )
            .map(Some)
        }
        "terminal.zmodem.accept_receive" => {
            let Some(transfer_id) = zmodem_transfer_id_from_request(request) else {
                return Ok(None);
            };
            let Some(destination) = request
                .get("destination")
                .and_then(serde_json::Value::as_str)
                .filter(|value| !value.is_empty() && value.len() <= 4096 && !value.contains('\0'))
            else {
                return Ok(None);
            };
            STORE
                .get(session_id)?
                .accept_zmodem_receive(transfer_id, std::path::Path::new(destination))?;
            request_json_response(serde_json::json!({ "accepted": true }))
        }
        "terminal.zmodem.accept_send" => {
            let Some(transfer_id) = zmodem_transfer_id_from_request(request) else {
                return Ok(None);
            };
            let Some(files) = request
                .get("files")
                .and_then(serde_json::Value::as_array)
                .filter(|files| !files.is_empty() && files.len() <= 256)
            else {
                return Ok(None);
            };
            let mut paths = Vec::with_capacity(files.len());
            for file in files {
                let Some(path) = file.as_str().filter(|value| {
                    !value.is_empty() && value.len() <= 4096 && !value.contains('\0')
                }) else {
                    return Ok(None);
                };
                paths.push(std::path::PathBuf::from(path));
            }
            STORE
                .get(session_id)?
                .accept_zmodem_send(transfer_id, &paths)?;
            request_json_response(serde_json::json!({ "accepted": true }))
        }
        "terminal.zmodem.resolve_recovery" => {
            let Some(token) = request
                .get("recoveryToken")
                .and_then(serde_json::Value::as_str)
                .filter(|value| {
                    value.len() == 32 && value.bytes().all(|byte| byte.is_ascii_hexdigit())
                })
            else {
                return Ok(None);
            };
            let path = match STORE.get(session_id) {
                Ok(session) => session.resolve_zmodem_recovery(token),
                Err(SessionError::MissingSession(_)) => {
                    crate::zmodem::resolve_tombstoned_recovery(token, session_id)
                }
                Err(error) => return Err(error),
            };
            match path {
                Some(path) => request_json_response(serde_json::json!({
                    "available": true,
                    "path": path.to_string_lossy(),
                })),
                None => request_json_response(serde_json::json!({
                    "available": false,
                })),
            }
        }
        "terminal.zmodem.consume_recovery" => {
            let Some(token) = request
                .get("recoveryToken")
                .and_then(serde_json::Value::as_str)
                .filter(|value| {
                    value.len() == 32 && value.bytes().all(|byte| byte.is_ascii_hexdigit())
                })
            else {
                return Ok(None);
            };
            request_json_response(serde_json::json!({
                "consumed": crate::zmodem::consume_recovery(token, session_id),
            }))
        }
        "terminal.zmodem.dismiss_recovery" => {
            let Some(token) = request
                .get("recoveryToken")
                .and_then(serde_json::Value::as_str)
                .filter(|value| {
                    value.len() == 32 && value.bytes().all(|byte| byte.is_ascii_hexdigit())
                })
            else {
                return Ok(None);
            };
            request_json_response(serde_json::json!({
                "dismissed": crate::zmodem::dismiss_recovery(token, session_id),
            }))
        }
        "terminal.zmodem.cancel" => {
            let Some(transfer_id) = zmodem_transfer_id_from_request(request) else {
                return Ok(None);
            };
            STORE.get(session_id)?.cancel_zmodem(transfer_id)?;
            request_json_response(serde_json::json!({ "cancelled": true }))
        }
        "terminal.zmodem.cancel_active" => {
            let outcome = STORE.get(session_id)?.cancel_active_zmodem()?;
            request_json_response(serde_json::json!({
                "reconciled": true,
                "outcome": outcome.as_str(),
            }))
        }
        "terminal.session.close_readiness" => {
            let (ready, reason) = STORE.get(session_id)?.close_readiness();
            request_json_response(serde_json::json!({
                "ready": ready,
                "reason": reason,
            }))
        }
        _ => Ok(None),
    }
}

#[cfg(test)]
mod live_screen_tests {
    use super::*;

    #[test]
    fn live_screen_uses_active_buffer_and_preserves_primary() {
        let mut terminal = Terminal::new(40, 6);
        terminal.process(b"shell output\r\nready> ");
        let before = live_screen_snapshot(&terminal);
        terminal.process(b"\x1b[?1049h\x1b[?1h\x1b[2J\x1b[Hvim content\x1b[3;5H");
        let screen = live_screen_snapshot(&terminal);
        assert_eq!(screen["alternateScreen"], true);
        assert_eq!(screen["applicationCursor"], true);
        assert_eq!(screen["cursorRow"], 2);
        assert_eq!(screen["cursorColumn"], 4);
        assert!(screen["text"].as_str().unwrap().contains("vim content"));
        assert!(!screen["text"].as_str().unwrap().contains("shell output"));
        assert_eq!(screen, live_screen_snapshot(&terminal));
        terminal.process(b"\x1b[?1049l\x1b[?1l");
        assert_eq!(live_screen_snapshot(&terminal), before);
    }

    #[test]
    fn live_screen_excludes_scrollback_and_observes_carriage_return_rewrites() {
        let mut terminal = Terminal::new(24, 3);
        for line in 0..20 {
            terminal.process(format!("old-{line}\r\n").as_bytes());
        }
        terminal.process(b"working\rfinished\x1b[K");
        let screen = live_screen_snapshot(&terminal);
        let text = screen["text"].as_str().unwrap();
        assert!(text.contains("finished"));
        assert!(!text.contains("old-0\n"));
        assert!(!text.contains("working"));
        assert_eq!(screen["rows"], 3);
    }
}
