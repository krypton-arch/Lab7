pipeline {
  agent any

  options {
    timestamps()
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }

  parameters {
    choice(
      name: 'DEPLOY_TARGET',
      choices: ['auto', 'staging', 'production', 'none'],
      description: 'Override automated branch-based deployment target'
    )
    booleanParam(
      name: 'SKIP_DOCKER',
      defaultValue: false,
      description: 'Skip Docker image build when running on an agent without Docker'
    )
    booleanParam(
      name: 'REQUIRE_PROD_APPROVAL',
      defaultValue: false,
      description: 'Pause for manual approval before deploying to production'
    )
  }

  environment {
    APP_VERSION = "1.0.${env.BUILD_NUMBER}"
    IMAGE_NAME  = "lab7-cicd-demo"
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Lint') {
      steps {
        script {
          runCmd('npm run lint')
        }
      }
    }

    stage('Test') {
      steps {
        script {
          if (isUnix()) {
            sh 'mkdir -p reports && npm run test:junit'
          } else {
            powershell 'New-Item -ItemType Directory -Path reports -Force | Out-Null; npm run test:junit'
          }
        }
      }
      post {
        always {
          junit allowEmptyResults: false, testResults: 'reports/junit.xml'
        }
      }
    }

    stage('Build Artifact') {
      steps {
        script {
          runCmd('npm run build')
        }
        archiveArtifacts artifacts: 'dist/**', fingerprint: true
      }
    }

    stage('Build Docker Image') {
      when {
        expression { return !params.SKIP_DOCKER }
      }
      steps {
        script {
          runCmd("docker build -t ${env.IMAGE_NAME}:${env.APP_VERSION} -t ${env.IMAGE_NAME}:latest .")
        }
      }
    }

    stage('Deploy to Staging') {
      when {
        anyOf {
          expression { return params.DEPLOY_TARGET == 'staging' || params.DEPLOY_TARGET == 'production' }
          allOf {
            expression { return params.DEPLOY_TARGET == 'auto' }
            anyOf {
              branch 'develop'
              branch 'main'
              expression { return env.BRANCH_NAME == null }
            }
          }
        }
      }
      steps {
        script {
          deployApp('staging', env.APP_VERSION, params.SKIP_DOCKER)
        }
      }
    }

    stage('Approve Production') {
      when {
        allOf {
          expression { return params.REQUIRE_PROD_APPROVAL }
          anyOf {
            expression { return params.DEPLOY_TARGET == 'production' }
            allOf {
              expression { return params.DEPLOY_TARGET == 'auto' }
              branch 'main'
            }
          }
        }
      }
      steps {
        input message: "Approve production deployment for v${env.APP_VERSION}?", ok: 'Deploy'
      }
    }

    stage('Deploy to Production') {
      when {
        anyOf {
          expression { return params.DEPLOY_TARGET == 'production' }
          allOf {
            expression { return params.DEPLOY_TARGET == 'auto' }
            anyOf {
              branch 'main'
              expression { return env.BRANCH_NAME == null }
            }
          }
        }
      }
      steps {
        script {
          deployApp('production', env.APP_VERSION, params.SKIP_DOCKER)
        }
      }
    }
  }

  post {
    success {
      echo "CI/CD pipeline completed successfully for version ${env.APP_VERSION}."
    }
    failure {
      echo "CI/CD pipeline failed for version ${env.APP_VERSION}."
    }
    always {
      archiveArtifacts artifacts: 'reports/**', allowEmptyArchive: true
    }
  }
}

def runCmd(String cmd) {
  if (isUnix()) {
    sh cmd
  } else {
    bat cmd
  }
}

def deployApp(String targetEnv, String appVersion, boolean skipDocker) {
  def mode = skipDocker ? 'artifact' : 'auto'
  if (isUnix()) {
    sh "DEPLOY_MODE=${mode} bash deploy/deploy.sh ${targetEnv} ${appVersion}"
  } else {
    powershell "& './deploy/deploy.ps1' -Environment '${targetEnv}' -AppVersion '${appVersion}' -Mode '${mode}'"
  }
}
