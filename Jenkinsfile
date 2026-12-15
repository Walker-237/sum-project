pipeline {
    agent any

    options {
        // Two builds at once would fight over the same image
        disableConcurrentBuilds()
    }

    triggers {
        // Check GitHub every minute and build only if there is a new commit
        pollSCM('* * * * *')
    }

    environment {
        CONTAINER_ID   = 'none'   // replaced in the Run stage
        SUM_PY_PATH    = "${WORKSPACE}/sum.py"
        DIR_PATH       = "${WORKSPACE}"
        TEST_FILE_PATH = "${WORKSPACE}/test_variables.txt"
        IMAGE_NAME     = 'sum-python'
        CONTAINER_NAME = "sum-python-build-${BUILD_NUMBER}"
        TRIVY_IMAGE    = 'aquasec/trivy:0.69.3'
    }

    stages {
        stage('Build') {
            steps {
                // Stop early with a clear error if the script is missing
                sh "test -f '${SUM_PY_PATH}'"
                sh "docker build -t ${IMAGE_NAME}:${BUILD_NUMBER} '${DIR_PATH}'"
            }
        }

        stage('Run') {
            steps {
                script {
                    def output = sh(script: "docker run -d --name ${CONTAINER_NAME} ${IMAGE_NAME}:${BUILD_NUMBER}", returnStdout: true)
                    CONTAINER_ID = output.trim()
                    echo "Container started: ${CONTAINER_ID}"
                }
            }
        }

        stage('Test') {
            steps {
                script {
                    def results = []
                    def failures = 0

                    // 1. Valid sums, read from test_variables.txt
                    def testLines = readFile(TEST_FILE_PATH).split('\n')
                    for (line in testLines) {
                        if (line.trim().isEmpty()) {
                            continue
                        }
                        def vars = line.trim().split(' ')
                        def arg1 = vars[0]
                        def arg2 = vars[1]
                        def expectedSum = vars[2].toFloat()
                        def output = sh(script: "docker exec ${CONTAINER_ID} python /app/sum.py ${arg1} ${arg2}", returnStdout: true)
                        def result = output.trim().toFloat()

                        if (result == expectedSum) {
                            echo "SUCCESS: ${arg1} + ${arg2} = ${result}"
                            results << testCase("sum ${arg1} + ${arg2}", '')
                        } else {
                            echo "FAILURE: ${arg1} + ${arg2} = ${result}, expected ${expectedSum}"
                            results << testCase("sum ${arg1} + ${arg2}", "got ${result}, expected ${expectedSum}")
                            failures++
                        }
                    }

                    // 2. Invalid inputs: sum.py must refuse them with exit code 1
                    def invalidInputs = ['abc 5', '5', '1 2 3']
                    for (args in invalidInputs) {
                        def status = sh(script: "docker exec ${CONTAINER_ID} python /app/sum.py ${args}", returnStatus: true)
                        if (status == 1) {
                            echo "SUCCESS: invalid input '${args}' was refused"
                            results << testCase("invalid input ${args}", '')
                        } else {
                            echo "FAILURE: invalid input '${args}' returned exit code ${status}"
                            results << testCase("invalid input ${args}", "exit code ${status}, expected 1")
                            failures++
                        }
                    }

                    // 3. Report in JUnit format, so Jenkins can display the results
                    writeFile file: 'test-results.xml', text: '<testsuite name="sum.py">\n' + results.join('\n') + '\n</testsuite>\n'

                    if (failures > 0) {
                        error "${failures} test(s) failed: the image will not be deployed"
                    }
                    echo 'All tests passed'
                }
            }
            post {
                always {
                    junit testResults: 'test-results.xml', allowEmptyResults: true
                }
            }
        }

        stage('Security Scan') {
            steps {
                // Informative only: the base image is imposed, so its vulnerabilities do not block Deploy
                catchError(buildResult: 'SUCCESS', stageResult: 'UNSTABLE') {
                    sh "docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v trivy-cache:/root/.cache/ ${TRIVY_IMAGE} image --scanners vuln --severity HIGH,CRITICAL ${IMAGE_NAME}:${BUILD_NUMBER} > trivy-report.txt"
                    sh 'cat trivy-report.txt'
                }
                archiveArtifacts artifacts: 'trivy-report.txt', allowEmptyArchive: true
            }
        }

        stage('Deploy') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'dockerhub-credentials', usernameVariable: 'DOCKER_USER', passwordVariable: 'DOCKER_TOKEN')]) {
                    // Single quotes: the shell reads the token, so it never appears in the logs
                    sh '''
                        echo "$DOCKER_TOKEN" | docker login -u "$DOCKER_USER" --password-stdin
                        docker tag "$IMAGE_NAME:$BUILD_NUMBER" "$DOCKER_USER/$IMAGE_NAME:$BUILD_NUMBER"
                        docker tag "$IMAGE_NAME:$BUILD_NUMBER" "$DOCKER_USER/$IMAGE_NAME:latest"
                        docker push "$DOCKER_USER/$IMAGE_NAME:$BUILD_NUMBER"
                        docker push "$DOCKER_USER/$IMAGE_NAME:latest"
                    '''
                }
            }
            post {
                always {
                    sh 'docker logout'
                }
            }
        }
    }

    post {
        always {
            // Runs whatever the result; "|| true" covers the case where the container was never created
            sh "docker stop -t 2 ${CONTAINER_NAME} || true"
            sh "docker rm ${CONTAINER_NAME} || true"
        }
        success {
            echo 'Pipeline finished: image tested and deployed to DockerHub'
        }
        failure {
            echo 'Pipeline failed: check the red stage above'
        }
    }
}

// Builds one line of the JUnit report (an empty message means that the test passed)
def testCase(name, message) {
    if (message == '') {
        return "  <testcase classname=\"sum\" name=\"${name}\"/>"
    }
    return "  <testcase classname=\"sum\" name=\"${name}\"><failure message=\"${message}\"/></testcase>"
}
